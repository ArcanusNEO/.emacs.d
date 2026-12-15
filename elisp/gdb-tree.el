;;; gdb-tree.el --- Debug any executable file with gdb following its process tree -*- lexical-binding: t; -*-

(require 'gdb-mi)

(defconst gdb-tree-settings
  '("set non-stop on"
    "set detach-on-fork off"
    "set follow-fork-mode parent"
    "set breakpoint pending on")
  "GDB settings sent when a session starts: every forked process stays under
control, the tree runs on its own, and breakpoints in sources that are not
loaded yet stay pending.")

(defun gdb-tree-executable-p (file)
  "Return non-nil if gdb can use FILE as the program itself.
Ask gdb instead of guessing the format: anything its BFD knows counts."
  (zerop (call-process "gdb" nil (list nil nil) nil
                       "-nx" "-batch" "--exec" (expand-file-name file))))

(defvar-local gdb-tree-stopped-thread nil
  "Thread that stopped at a breakpoint and keeps the gdb-mi focus.")

(defun gdb-tree-focus ()
  "Return the focused thread of the current gdb session, if any."
  (and (buffer-live-p gud-comint-buffer)
       (buffer-local-value 'gdb-tree-stopped-thread gud-comint-buffer)))

(defun gdb-tree-drop-focus ()
  "Drop the focus of the current gdb session."
  (with-current-buffer gud-comint-buffer
    (setq gdb-tree-stopped-thread nil)))

(defun gdb-tree-thread-groups ()
  "Set `gdb-active-process' according to the thread groups still alive.
gdb-mi clears it on any exit, even while sibling processes keep running."
  (setq gdb-active-process
        (seq-some (lambda (group)
                    (and (gdb-mi--field group 'pid)
                         (not (equal (gdb-mi--field group 'pid) "0"))))
                  (gdb-mi--field (gdb-mi--partial-output) 'groups))))

(defun gdb-tree-focus-alive ()
  "Drop the focus if its thread no longer exists (-thread-info handler)."
  (unless (seq-some (lambda (thread)
                      (equal (gdb-mi--field thread 'id) (gdb-tree-focus)))
                    (gdb-mi--field (gdb-mi--partial-output) 'threads))
    (gdb-tree-drop-focus)))

(defun gdb-tree-stopped (result)
  "Track the followed process tree on `*stopped' records.
Keep focus on a stopped thread only if gdb-mi selected it.  GDB can
re-select the shell thread while cleaning up exited siblings.
An exit re-checks which processes are still alive."
  (let ((thread (gdb-mi--field result 'thread-id)))
    (if thread
        (with-current-buffer gud-comint-buffer
          (when (equal thread gdb-thread-number)
            (setq gdb-tree-stopped-thread thread)))
      (gdb-input "-list-thread-groups" #'gdb-tree-thread-groups)
      (when (gdb-tree-focus)
        (gdb-input (concat "-thread-info --thread " (gdb-tree-focus))
                   #'gdb-tree-focus-alive)))))

(defun gdb-tree-thread-selected (orig token output-field)
  "Hold the focus on the stopped thread while it is stopped."
  (let ((id (gdb-mi--field (gdb-mi--from-string output-field) 'id)))
    (unless (and (gdb-tree-focus) (not (equal id (gdb-tree-focus))))
      (funcall orig token output-field))))

(defun gdb-tree-running (_token output-field)
  "Drop the focus once the stopped thread runs again."
  (let ((id (gdb-mi--field (gdb-mi--from-string output-field) 'thread-id)))
    (when (and (gdb-tree-focus)
               (or (string-equal id "all") (equal id (gdb-tree-focus))))
      (gdb-tree-drop-focus))))

(defun gdb-tree-select-thread (&rest _args)
  "An explicit thread selection drops the focus."
  (gdb-tree-drop-focus))

(defun gdb-tree-check-input (input)
  "Drop focus when INPUT explicitly selects a thread or inferior."
  (when (and gdb-tree-stopped-thread (zerop gdb-control-level)
             (not gdb-continuation)
             (string-match-p
              (rx bos (or (seq (or "thread" "t") (+ blank) (+ digit) (? "." (+ digit)))
                          (seq "inferior" (+ blank) (+ digit))) eos)
              (string-trim input)))
    (setq gdb-tree-stopped-thread nil)))

(advice-add 'gdb-thread-selected :around #'gdb-tree-thread-selected)
(advice-add 'gdb-running :after #'gdb-tree-running)
(advice-add 'gdb-select-thread :before #'gdb-tree-select-thread)

(defun gdb-run-file ()
  "Run this buffer's file under gdb, following every process it spawns.
When gdb can use it as the program itself it is handed over directly;
otherwise it is started through `shell-file-name' with `shell-command-switch',
the way Emacs runs any shell command and the way a terminal runs a script
the kernel cannot exec.  Breakpoints set in source buffers beforehand
stay pending until a process with that source runs."
  (interactive)
  (unless (and buffer-file-name (file-executable-p buffer-file-name))
    (user-error "%s is not an executable file" (buffer-name)))
  (let* ((gud-chdir-before-run nil)
         (gdb-non-stop-setting t)
         (file (expand-file-name buffer-file-name))
         (program (gdb-tree-executable-p file)))
    (unless program
      (setq gdb-main-file file))
    (gdb (combine-and-quote-strings
          (if program
              (list "gdb" "-i=mi" "--args" file)
            (list "gdb" "-i=mi" "--args" shell-file-name shell-command-switch
                  (shell-quote-argument file))))))
  (with-current-buffer gud-comint-buffer
    (setq-local gdb-non-stop-setting t)
    (add-hook 'gdb-stopped-functions #'gdb-tree-stopped nil t)
    (add-hook 'comint-input-filter-functions #'gdb-tree-check-input nil t))
  (process-send-string
   (get-buffer-process gud-comint-buffer)
   (concat (mapconcat #'identity gdb-tree-settings "\n") "\n")))

(provide 'gdb-tree)
;;; gdb-tree.el ends here
