;;; eglot-groovy-hook.el --- Eglot classpath integration for Groovy -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'eglot)
(require 'json)
(require 'project)

(defconst eglot-groovy-hook--library-file
  (or load-file-name
      (locate-library "eglot-groovy-hook")
      (error "Cannot locate eglot-groovy-hook library")))

(defgroup eglot-groovy-hook nil
  "Groovy language server integration."
  :group 'tools)

(defcustom eglot-groovy-hook-java-home nil
  "JDK used by Gradle and Maven classpath resolver.
If nil, use the JAVA_HOME environment variable."
  :type '(choice (const :tag "Use JAVA_HOME environment variable" nil)
                 (directory :tag "Explicit path"))
  :group 'eglot-groovy-hook)

(defcustom eglot-groovy-hook-timeout 600
  "Timeout in seconds for Gradle and Maven classpath resolution."
  :type 'integer
  :group 'eglot-groovy-hook)

(defconst eglot-groovy-hook--build-file-names
  '("build.gradle" "build.gradle.kts"
    "settings.gradle" "settings.gradle.kts"
    "gradle.properties" "libs.versions.toml" "pom.xml"))

(defconst eglot-groovy-hook--ignored-directories
  '(".git" ".gradle" ".idea" ".mvn" "build" "dist" "node_modules" "out" "target"))

(defconst eglot-groovy-hook--gradle-build-files
  '("build.gradle" "build.gradle.kts"))

(defconst eglot-groovy-hook--gradle-settings-files
  '("settings.gradle" "settings.gradle.kts"))

(defconst eglot-groovy-hook--gradle-init-script
  "import java.util.Base64

def groovyLsEncode = { value ->
    Base64.encoder.encodeToString(value.toString().getBytes('UTF-8'))
}

allprojects {
    tasks.register('groovyLsPrintClasspath') {
        doLast {
            def paths = new LinkedHashSet<File>()
            ['testCompileClasspath', 'testRuntimeClasspath',
             'compileClasspath', 'runtimeClasspath'].each { name ->
                def configuration = project.configurations.findByName(name)
                if (configuration != null && configuration.canBeResolved) {
                    def view = configuration.incoming.artifactView { it.lenient = true }
                    view.files.each { paths.add(it) }
                }
            }

            def sourceSets = project.extensions.findByName('sourceSets')
            if (sourceSets != null) {
                sourceSets.each { sourceSet ->
                    paths.addAll(sourceSet.output.classesDirs.files)
                    if (sourceSet.output.resourcesDir != null) {
                        paths.add(sourceSet.output.resourcesDir)
                    }
                }
            }

            paths.findAll { it.exists() }.each { entry ->
                println('GROOVY_LS_CP_V1::' +
                        groovyLsEncode(project.projectDir.absolutePath) + '::' +
                        groovyLsEncode(entry.absolutePath))
            }
        }
    }
}
")

(cl-defstruct eglot-groovy-hook--state
  root
  process
  refresh-timer
  refresh-pending)

(defvar eglot-groovy-hook--states (make-hash-table :test #'eq :weakness 'key))

(defun eglot-groovy-hook--get-java-home ()
  "Return the Java home directory to use for classpath resolution."
  (or eglot-groovy-hook-java-home
      (getenv "JAVA_HOME")
      (error "Neither eglot-groovy-hook-java-home nor JAVA_HOME is set")))

(defun eglot-groovy-hook--state (server root)
  (or (gethash server eglot-groovy-hook--states)
      (let ((state (make-eglot-groovy-hook--state :root (file-truename root))))
        (puthash server state eglot-groovy-hook--states)
        state)))

(defun eglot-groovy-hook--log-errors (root errors)
  (when errors
    (with-current-buffer (get-buffer-create "*eglot-groovy-hook-classpath-errors*")
      (goto-char (point-max))
      (insert (format-time-string "\n[%Y-%m-%d %H:%M:%S] "))
      (insert root "\n")
      (dolist (error errors)
        (insert (format "%s: %s\n"
                        (or (alist-get 'projectPath error) root)
                        (or (alist-get 'message error) "Unknown error")))))))

(defun eglot-groovy-hook--notify-batch-complete (server)
  (when (jsonrpc-running-p server)
    (jsonrpc-notify server :groovy/classpathBatchComplete
                    '(:source "emacs-classpath-resolver"))))

(defun eglot-groovy-hook--walk-build-files (root)
  "Return (GRADLE-BUILDS GRADLE-SETTINGS MAVEN-POMS) under ROOT."
  (let (gradle-builds gradle-settings maven-poms)
    (cl-labels
        ((walk (directory)
           (when (file-accessible-directory-p directory)
             (dolist (name (directory-files directory))
               (unless (string-prefix-p "." name)
                 (let ((path (expand-file-name name directory)))
                   (cond
                    ((file-directory-p path)
                     (unless (or (member name eglot-groovy-hook--ignored-directories)
                                 (file-symlink-p path))
                       (walk path)))
                    ((member name eglot-groovy-hook--gradle-build-files)
                     (push path gradle-builds))
                    ((member name eglot-groovy-hook--gradle-settings-files)
                     (push path gradle-settings))
                    ((string= name "pom.xml")
                     (push path maven-poms)))))))))
      (walk root))
    (list (nreverse gradle-builds)
          (nreverse gradle-settings)
          (nreverse maven-poms))))

(defun eglot-groovy-hook--gradle-roots (builds settings)
  "Return Gradle project roots from BUILDS and SETTINGS files."
  (let ((roots (mapcar (lambda (s) (file-name-directory (file-truename s)))
                       settings)))
    (dolist (build builds)
      (let ((directory (file-name-directory (file-truename build))))
        (unless (cl-some (lambda (root) (file-in-directory-p directory root))
                         roots)
          (push directory roots))))
    (sort roots
          (lambda (a b)
            (let ((a-depth (length (split-string a "/" t)))
                  (b-depth (length (split-string b "/" t))))
              (if (= a-depth b-depth)
                  (string< a b)
                (< a-depth b-depth)))))))

(defun eglot-groovy-hook--start-process (name command stderr &rest args)
  "Start COMMAND as NAME, keeping diagnostics in buffer STDERR out of stdout."
  (let ((pipe (make-pipe-process :name (concat name "-stderr") :buffer stderr
                                 :noquery t :sentinel #'ignore))
        process)
    (unwind-protect
        (setq process
              (apply #'make-process :name name :command command :stderr pipe
                     :connection-type 'pipe :noquery t args))
      (unless process (delete-process pipe)))))

(defun eglot-groovy-hook--run-build (root program wrapper &rest args)
  "Run PROGRAM with ARGS in ROOT, preferring a project WRAPPER.
Collect stdout in the current buffer and report both streams on failure."
  (let* ((default-directory (file-name-as-directory root))
         (dir (locate-dominating-file root wrapper))
         (file (and dir (expand-file-name wrapper dir)))
         (command (cond
                   ((and file (file-regular-p file))
                    (if (or (eq system-type 'windows-nt) (file-executable-p file))
                        (list file)
                      (list shell-file-name file)))
                   ((executable-find program) (list program))
                   (t (error "%s executable not found" program))))
         (java-home (eglot-groovy-hook--get-java-home))
         (stdout (current-buffer)))
    (with-temp-buffer
      (let* ((process
              (with-environment-variables
                  (("JAVA_HOME" java-home)
                   ("PATH" (concat (expand-file-name "bin" java-home)
                                   path-separator (getenv "PATH"))))
                (eglot-groovy-hook--start-process
                 program (append command args) (current-buffer)
                 :buffer stdout :sentinel #'ignore)))
             (stderr (get-buffer-process (current-buffer))))
        (unwind-protect
            (progn
              (process-send-eof process)
              (with-timeout (eglot-groovy-hook-timeout (error "%s timed out" program))
                (while (accept-process-output process))
                (while (accept-process-output stderr)))
              (unless (and (eq (process-status process) 'exit)
                           (zerop (process-exit-status process)))
                (error "%s %s %d: %s" program (process-status process)
                       (process-exit-status process)
                       (string-trim (concat (with-current-buffer stdout (buffer-string))
                                            "\n" (buffer-string))))))
          (when (process-live-p process)
            (delete-process process)))))))

(defun eglot-groovy-hook--gradle-root-covered-p (root projects)
  "Return non-nil when PROJECTS already contains a project under ROOT."
  (cl-some (lambda (project) (file-in-directory-p (car project) root)) projects))

(defun eglot-groovy-hook--resolve-gradle (roots projects errors)
  "Resolve Gradle classpath for ROOTS, updating PROJECTS and ERRORS."
  (let ((script-path (make-temp-file "eglot-groovy-hook-gradle-" nil ".init.gradle"
                                     eglot-groovy-hook--gradle-init-script)))
    (unwind-protect
        (dolist (root roots)
          (unless (eglot-groovy-hook--gradle-root-covered-p root projects)
            (condition-case err
                (with-temp-buffer
                  (eglot-groovy-hook--run-build
                   root "gradle" (if (eq system-type 'windows-nt) "gradlew.bat" "gradlew")
                   "--quiet" "--no-daemon"
                   ;; The task reads Project at execution time.  Older Gradle
                   ;; versions accept -D properties but not --no-configuration-cache.
                   "-Dorg.gradle.configuration-cache=false"
                   "-Dorg.gradle.unsafe.configuration-cache=false"
                   "--init-script" script-path
                   "--project-dir" root "groovyLsPrintClasspath")
                  (goto-char (point-min))
                  (while (re-search-forward "^GROOVY_LS_CP_V1::\\([^:]+\\)::\\(.+\\)$" nil t)
                    (let* ((project (decode-coding-string
                                     (base64-decode-string (match-string 1)) 'utf-8))
                           (entry (decode-coding-string
                                   (base64-decode-string (match-string 2)) 'utf-8))
                           (key (directory-file-name (file-truename project))))
                      (when (file-exists-p entry)
                        (push entry (alist-get key projects nil nil #'equal))))))
              (error
               (push `((projectPath . ,root) (message . ,(error-message-string err)))
                     errors)))))
      (delete-file script-path))
    (cons projects errors)))

(defun eglot-groovy-hook--resolve-maven (poms projects errors)
  "Resolve Maven classpath for POMS, updating PROJECTS and ERRORS."
  (dolist (pom poms)
    (let ((root (directory-file-name (file-name-directory (file-truename pom)))))
      (unless (assoc root projects)
        (condition-case err
            (let ((output-file (make-temp-file "eglot-groovy-hook-maven-" nil ".txt")))
              (unwind-protect
                  (with-temp-buffer
                    (eglot-groovy-hook--run-build
                     root "mvn" (if (eq system-type 'windows-nt) "mvnw.cmd" "mvnw")
                     ;; Each POM gets its own output file, not a shared reactor output.
                     "--quiet" "--non-recursive" "--file" pom "dependency:build-classpath"
                     "-Dmdep.includeScope=test"
                     "-Dmdep.outputAbsoluteArtifactFilename=true"
                     (concat "-Dmdep.outputFile=" output-file))
                    (erase-buffer)
                    (insert-file-contents output-file)
                    (dolist (entry (append (split-string (string-trim (buffer-string))
                                                         path-separator t)
                                           '("target/classes" "target/test-classes")))
                      (let ((path (expand-file-name entry root)))
                        (when (file-exists-p path)
                          (push path (alist-get root projects nil nil #'equal))))))
                (delete-file output-file)))
          (error
           (push `((projectPath . ,root) (message . ,(error-message-string err)))
                 errors))))))
  (cons projects errors))

(defun eglot-groovy-hook--resolve-classpath (root)
  "Resolve Gradle and Maven classpaths under ROOT.
Returns (PROJECTS . ERRORS) where PROJECTS is an alist of
(PROJECT-PATH . ENTRIES) and ERRORS is a list of error alists."
  (pcase-let* ((`(,builds ,settings ,poms) (eglot-groovy-hook--walk-build-files root))
               (roots (eglot-groovy-hook--gradle-roots builds settings))
               (`(,projects . ,errors) (eglot-groovy-hook--resolve-gradle roots nil nil)))
    (eglot-groovy-hook--resolve-maven poms projects errors)))

(defun eglot-groovy-hook--batch-resolve (root)
  "Resolve ROOT in the isolated batch Emacs and print the result."
  ;; Interrupting batch Emacs runs `kill-emacs-hook' but skips unwind-protect.
  (let* ((dir (make-temp-file "eglot-groovy-hook-" t))
         (temporary-file-directory (file-name-as-directory dir)))
    (add-hook 'kill-emacs-hook (lambda () (delete-directory dir t)))
    (prin1 (eglot-groovy-hook--resolve-classpath root))))

(defun eglot-groovy-hook--helper-command (root)
  "Return the isolated Emacs command used to resolve classpaths under ROOT."
  (list (expand-file-name invocation-name invocation-directory)
        "--batch" "--quick"
        "--eval"
        (format "(progn \
(setq shell-file-name %S) \
(setq eglot-groovy-hook-java-home %S) \
(setq eglot-groovy-hook-timeout %d) \
(load %S nil t) \
(eglot-groovy-hook--batch-resolve %S))"
                shell-file-name
                (eglot-groovy-hook--get-java-home)
                eglot-groovy-hook-timeout
                eglot-groovy-hook--library-file
                root)))

(defun eglot-groovy-hook--project-uri (path)
  "Return the LSP URI for the canonical project directory PATH."
  ;; Emacs 30 treats literal percent signs as existing URI escapes.
  (eglot-path-to-uri (if (aref url-path-allowed-chars ?%)
                         (string-replace "%" "%25" path)
                       path)
                     :truenamep t))

(defun eglot-groovy-hook--stop-helper (server)
  "Discard pending work and interrupt SERVER's batch Emacs on shutdown."
  (when-let* ((state (gethash server eglot-groovy-hook--states)))
    (remhash server eglot-groovy-hook--states)
    (when-let* ((timer (eglot-groovy-hook--state-refresh-timer state)))
      (cancel-timer timer))
    (when-let* ((process (eglot-groovy-hook--state-process state))
                ((process-live-p process)))
      (interrupt-process process))))

;; A server can outlive every buffer that ran `eglot-managed-mode-hook'.
(advice-add 'eglot--on-shutdown :after #'eglot-groovy-hook--stop-helper)

(defun eglot-groovy-hook--handle-helper-exit (process _event)
  (when-let* (((memq (process-status process) '(exit signal)))
              (server (process-get process 'eglot-groovy-hook-server))
              (state (gethash server eglot-groovy-hook--states))
              ((eq process (eglot-groovy-hook--state-process state)))
              (root (eglot-groovy-hook--state-root state)))
    (setf (eglot-groovy-hook--state-process state) nil)
    ;; A pending save timer will start the next build after the debounce delay.
    (when (and (jsonrpc-running-p server)
               (not (eglot-groovy-hook--state-refresh-timer state)))
      (if (eglot-groovy-hook--state-refresh-pending state)
          (eglot-groovy-hook--run-helper server root)
        (condition-case error
            (if (not (= (process-exit-status process) 0))
                (progn
                  (eglot-groovy-hook--log-errors
                   root
                   `(((projectPath . ,root)
                      (message . "Classpath resolver subprocess failed"))))
                  (message "Groovy classpath resolver failed for %s" root))
              (let* ((output (apply #'concat
                                    (nreverse
                                     (process-get process
                                                  'eglot-groovy-hook-output))))
                     (result (read output))
                     (projects (car result))
                     (errors (cdr result))
                     (sent 0))
                (when (jsonrpc-running-p server)
                  (dolist (project-entry projects)
                    (let* ((project-path (car project-entry))
                           (entries (cdr project-entry))
                           (unique-entries (delete-dups (nreverse entries))))
                      (when unique-entries
                        (jsonrpc-notify
                         server :groovy/classpathUpdate
                          `(:projectUri ,(eglot-groovy-hook--project-uri project-path)
                           :projectPath ,project-path
                           :entries ,(vconcat unique-entries)))
                        (cl-incf sent)))))
                (eglot-groovy-hook--log-errors root errors)
                (message "Groovy classpath: sent %d project(s), %d error(s)"
                         sent (length errors))))
          (error
           (eglot-groovy-hook--log-errors
            root
            `(((projectPath . ,root)
               (message . ,(error-message-string error)))))
           (message "Failed to process Groovy classpath: %s"
                    (error-message-string error))))
        ;; Delegated startup must always be released.
        (condition-case error
            (eglot-groovy-hook--notify-batch-complete server)
          (error
           (message "Failed to complete Groovy classpath batch: %s"
                    (error-message-string error))))))))

(defun eglot-groovy-hook--run-helper (server root)
  "Resolve ROOT for SERVER, coalescing requests while a build is running."
  (if (not (jsonrpc-running-p server))
      (eglot-groovy-hook--stop-helper server)
    (let ((state (eglot-groovy-hook--state server root)))
      (when-let* ((timer (eglot-groovy-hook--state-refresh-timer state)))
        (cancel-timer timer)
        (setf (eglot-groovy-hook--state-refresh-timer state) nil))
      (if (eglot-groovy-hook--state-process state)
          (setf (eglot-groovy-hook--state-refresh-pending state) t)
        (setf (eglot-groovy-hook--state-refresh-pending state) nil)
        (eglot-groovy-hook--start-helper server state)))))

(defun eglot-groovy-hook--start-helper (server state)
  (let ((root (eglot-groovy-hook--state-root state)))
    (condition-case error
        (let ((process
                (eglot-groovy-hook--start-process
                 "eglot-groovy-hook-classpath"
                 (eglot-groovy-hook--helper-command root)
                 (get-buffer-create "*eglot-groovy-hook-classpath-errors*")
                 :buffer nil
                 :coding 'utf-8-unix
                 :sentinel #'eglot-groovy-hook--handle-helper-exit
                 :filter
                 (lambda (proc output)
                   (process-put
                    proc 'eglot-groovy-hook-output
                    (cons output
                          (process-get proc 'eglot-groovy-hook-output)))))))
          (process-put process 'eglot-groovy-hook-server server)
          (setf (eglot-groovy-hook--state-process state) process)
          (message "Resolving Groovy classpath for %s" root))
      (error
       (eglot-groovy-hook--log-errors
        root
        `(((projectPath . ,root)
           (message . ,(error-message-string error)))))
       (eglot-groovy-hook--notify-batch-complete server)
       (message "Failed to start Groovy classpath resolver: %s"
                (error-message-string error))))))

(defun eglot-groovy-hook--managed-mode-hook ()
  (when-let* (((derived-mode-p 'groovy-mode))
              ((eglot-managed-p))
              (server (eglot-current-server))
              ((not (gethash server eglot-groovy-hook--states)))
              (project (eglot--project server)))
    (eglot-groovy-hook--run-helper server (project-root project))))

(add-hook 'eglot-managed-mode-hook #'eglot-groovy-hook--managed-mode-hook)

(defun eglot-groovy-hook-refresh-classpath ()
  "Resolve and resend the classpath for the current Groovy Eglot server."
  (interactive)
  (let* ((server (eglot-current-server))
         (state (and server (gethash server eglot-groovy-hook--states))))
    (unless state
      (user-error "Current buffer is not managed by a Groovy Eglot server"))
    (eglot-groovy-hook--run-helper server (eglot-groovy-hook--state-root state))))

(defun eglot-groovy-hook--build-file-p (file)
  (and file
       (member (file-name-nondirectory file) eglot-groovy-hook--build-file-names)))

(defun eglot-groovy-hook--server-for-file (file)
  (let (best-server best-length)
    (maphash
     (lambda (server state)
       (let ((root (eglot-groovy-hook--state-root state)))
         (when (and (jsonrpc-running-p server)
                    (file-in-directory-p file root)
                    (or (null best-length) (> (length root) best-length)))
           (setq best-server server
                 best-length (length root)))))
     eglot-groovy-hook--states)
    best-server))

(defun eglot-groovy-hook--refresh-after-build-file-save ()
  (when (eglot-groovy-hook--build-file-p buffer-file-name)
    (when-let* ((server (eglot-groovy-hook--server-for-file buffer-file-name))
                (state (gethash server eglot-groovy-hook--states)))
      (when (timerp (eglot-groovy-hook--state-refresh-timer state))
        (cancel-timer (eglot-groovy-hook--state-refresh-timer state)))
      (setf (eglot-groovy-hook--state-refresh-timer state)
            (run-at-time 3 nil #'eglot-groovy-hook--run-helper
                         server (eglot-groovy-hook--state-root state))))))

(add-hook 'after-save-hook #'eglot-groovy-hook--refresh-after-build-file-save)

(provide 'eglot-groovy-hook)
;;; eglot-groovy-hook.el ends here
