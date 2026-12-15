;;; init.el -*- lexical-binding: t; -*-

(setq-default warning-minimum-level :error)

(add-to-list 'load-path "/etc/emacs/extern")
(add-to-list 'load-path "/etc/emacs/elisp")
(add-to-list 'load-path (expand-file-name "extern" user-emacs-directory))
(add-to-list 'load-path (expand-file-name "elisp" user-emacs-directory))

(require 'cl-lib)
(require 'dabbrev)
(require 'goto-chg)
(require 'whole-line-or-region)
(require 'cape)
(require 'cape-keyword)
(require 'yaml-mode)
(require 'csv-mode)
(require 'clang-format)
(require 'eglot)
(require 'ox-reveal)
(require 'corfu)
(require 'multiple-cursors)
(require 'web-mode)
(require 'android-mode)
(require 'markdown-mode)
(require 'go-mode)
(require 'jdecomp)
(require 'typescript-mode)
(require 'powershell)
(require 'minuet)
(require 'groovy-mode)
(require 'inf-groovy)
(require 'groovy-electric)
;; (require 'grails-mode)
(require 'eglot-groovy-hook)
(require 'cmake-mode)
(require 'gud)
(require 'gdb-mi)
(require 'dape)
(require 'gdb-tree)
(require 'dockerfile-mode)

(whole-line-or-region-global-mode 1)
(delete-selection-mode 1)
(electric-indent-mode 1)
(electric-pair-mode 0)
(global-auto-revert-mode 1)
(global-prettify-symbols-mode 1)
(global-subword-mode 1)
(menu-bar-mode 0)
(tool-bar-mode 0)
(winner-mode 1)
(jdecomp-mode 1)

(put 'dired-find-alternate-file 'disabled nil)
(put 'downcase-region 'disabled nil)
(put 'erase-buffer 'disabled nil)
(put 'narrow-to-page 'disabled nil)
(put 'narrow-to-region 'disabled nil)
(put 'scroll-left 'disabled nil)
(put 'upcase-region 'disabled nil)

(set-default-coding-systems 'utf-8)
(set-keyboard-coding-system 'utf-8-unix)
(set-language-environment 'utf-8)
(set-terminal-coding-system 'utf-8-unix)

(setq-default auto-save-default nil)
(setq-default bookmark-save-flag nil)
(setq-default create-lockfiles nil)
(setq-default make-backup-files nil)
(save-place-mode 1)
(setq-default initial-scratch-message "")
(setq-default initial-major-mode 'fundamental-mode)
(setq-default duplicate-region-final-position 1)
(setq-default duplicate-line-final-position 1)
(setq-default mark-ring-max 4096)
(setq-default global-mark-ring-max 4096)
(setq-default set-mark-command-repeat-pop t)
(setq-default wdired-allow-to-change-permissions t)
(setq-default select-enable-clipboard t)
(setq-default select-enable-primary nil)
(setq-default select-active-regions nil)

(setq-default viper-inhibit-startup-message t)
(setq-default viper-expert-level 5)

(setq-default corfu-cycle t)
(setq-default corfu-preselect 'prompt)
(keymap-set corfu-map "TAB" #'corfu-next)
(keymap-set corfu-map "<backtab>" #'corfu-previous)
(custom-set-faces '(corfu-default ((t nil))))
(global-corfu-mode 1)

(if (display-graphic-p)
    (progn
      (setq-default x-select-enable-clipboard-manager nil)
      (set-face-attribute 'default nil :font "Ubuntu Mono" :height 160)
      (set-fontset-font t 'latin "Lucida Grande")
      (set-fontset-font t 'emoji "Apple Color Emoji")
      ;; East Asia CJK: 你好; こんにちは; 안녕하세요
      (set-fontset-font t 'han "PingFang SC")
      (set-fontset-font t 'han "PingFang TC" nil 'append)
      (set-fontset-font t 'han "PingFang HK" nil 'append)
      (set-fontset-font t 'bopomofo "PingFang TC")
      (set-fontset-font t 'kana "Hiragino Kaku Gothic ProN")
      (set-fontset-font t 'hangul "Apple SD Gothic Neo")
      (set-fontset-font t 'cjk-misc "Hiragino Kaku Gothic ProN"))
  (progn
    (require 'xclip)
    (xclip-mode 0)
    (global-set-key (kbd "C-c x") #'xclip-mode)
    (require 'corfu-terminal)
    (corfu-terminal-mode 1)))

(setq-default inhibit-startup-message t)
(setq-default search-whitespace-regexp "[-_ \t\n]+")
(setq-default use-short-answers t)
(setq-default display-time-24hr-format t)
(setq-default windmove-wrap-around t)
(setq-default split-width-threshold 1)
(setq-default indent-tabs-mode nil)
(setq-default tab-always-indent 'complete)
(setq-default tab-width 2)
(setq-default truncate-lines nil)
(setq-default word-wrap t)
(setq-default line-move-visual t)
(setq-default completion-ignore-case t)
(setq-default standard-indent 2)
(setq-default sh-basic-offset 2)
(setq-default c-basic-offset 2)
(setq-default js-indent-level 2)
(setq-default typescript-indent-level 2)
;; (setq-default python-indent-offset 2)
(setq-default yaml-indent-offset 2)
(setq-default compilation-ask-about-save nil)
(setq-default compilation-scroll-output t)
(setq-default gdb-debuginfod-enable-setting nil)
(setq-default gdb-many-windows t)
(setq-default gdb-show-main t)
(setq-default dape-buffer-window-arrangement 'gud)
(setq-default dape-info-hide-mode-line nil)
(dape-many-windows 1)
(add-hook 'dape-display-source-hook #'pulse-momentary-highlight-one-line)
(setq-default flymake-indicator-type nil)
(setq-default project-vc-extra-root-markers '(".dir-locals.el"))

(add-hook 'shell-mode-hook
          (lambda ()
            (when (eq major-mode 'shell-mode)
              (setq-local comint-process-echoes t))))

(defun indent-region-or-buffer ()
  (interactive)
  (if (use-region-p)
      (indent-region (region-beginning) (region-end))
    (indent-region (point-min) (point-max))))

(setq-default completion-at-point-functions
              `(cape-file
                ,(cape-capf-super
                  #'tags-completion-at-point-function
                  #'cape-dabbrev
                  #'cape-keyword
                  #'cape-abbrev
                  #'cape-dict)))

(add-hook 'emacs-lisp-mode-hook
          (lambda ()
            (setq-local completion-at-point-functions
                        `(cape-file
                          ,(cape-capf-super
                            #'elisp-completion-at-point
                            #'cape-dabbrev
                            #'cape-abbrev
                            #'cape-dict)
                          t))
            (local-set-key (kbd "C-M-i") #'indent-region-or-buffer)))

(add-hook 'makefile-mode-hook
          (lambda ()
            (setq-local completion-at-point-functions
                        `(cape-file
                          ,(cape-capf-super
                            #'makefile-completions-at-point
                            #'cape-dabbrev
                            #'cape-keyword
                            #'cape-abbrev
                            #'cape-dict)
                          t))))

;; (setq-default eglot-autoshutdown t)

(defun eglot-local-capf ()
  (cape-wrap-super
   #'eglot-completion-at-point
   #'cape-dabbrev
   #'cape-abbrev
   #'cape-dict))

(defun eglot-local-set-capf ()
  (if (eglot-managed-p)
      (progn
        (remove-hook 'completion-at-point-functions
                     #'eglot-completion-at-point t)
        (add-hook 'completion-at-point-functions
                  #'eglot-local-capf nil t)
        (add-hook 'completion-at-point-functions
                  #'cape-file nil t))
    (remove-hook 'completion-at-point-functions
                 #'cape-file t)
    (remove-hook 'completion-at-point-functions
                 #'eglot-local-capf t)))

(add-hook 'eglot-managed-mode-hook #'eglot-local-set-capf)

(keymap-set eglot-mode-map "M-r" #'eglot-rename)
(keymap-set eglot-mode-map "C-M-i" #'eglot-format)

(defun eglot-project-workspace (server project)
  "Return a stable temporary workspace for SERVER and PROJECT."
  (let* ((root (directory-file-name (file-truename (project-root project))))
         (hash (secure-hash 'sha256 root))
         (workspace (expand-file-name
                     (format "emacs-eglot-%s/%s/%s" (user-uid) server hash)
                     temporary-file-directory)))
    (with-file-modes #o700
      (make-directory workspace t))
    workspace))

(add-to-list 'eglot-server-programs '((nxml-mode) . ("lemminx")))
(add-hook 'nxml-mode-hook #'eglot-ensure)

(add-hook 'js-json-mode-hook
          (lambda ()
            (local-set-key (kbd "C-M-i") #'json-pretty-print-buffer)))

(defun c-indent-then-complete ()
  (interactive)
  (if (use-region-p)
      (c-indent-line-or-region nil t)
    (when (zerop (c-indent-line-or-region))
      (completion-at-point))))

(defun cc-mode-hook ()
  (interactive)
  (eglot-ensure)
  (local-set-key (kbd "M-<f5>") #'gdb-run-file)
  (local-set-key (kbd "TAB") #'c-indent-then-complete))

(add-to-list 'eglot-server-programs
             '((c-mode c++-mode) .
               ("clangd"
                "--enable-config"
                "--pch-storage=memory"
                "--clang-tidy"
                "--all-scopes-completion"
                "--header-insertion=never"
                "--completion-style=detailed"
                "--fallback-style=GNU"
                "--background-index")))
(add-hook 'c-mode-hook #'cc-mode-hook)
(add-hook 'c++-mode-hook #'cc-mode-hook)

;; pylsp
(add-hook 'python-mode-hook #'eglot-ensure)

(add-to-list 'auto-mode-alist '("\\.[cm]js\\'" . js-mode))
;; typescript-language-server
(add-hook 'js-mode-hook #'eglot-ensure)
(add-hook 'typescript-mode-hook #'eglot-ensure)

(setq-default jdecomp-decompiler-type 'cfr)

;; jdtls
(defvar eglot-jdtls-command
  '("jdtls" "-data" :workspace)
  "JDTLS command template with :workspace as the project data directory.")

(defun eglot-jdtls-contact (_interactive project)
  (cl-subst (eglot-project-workspace "jdtls" project)
            :workspace eglot-jdtls-command))

(add-to-list 'eglot-server-programs
             '((java-mode) . eglot-jdtls-contact))
(add-hook 'java-mode-hook
          (lambda ()
            (when (eq major-mode 'java-mode)
              (eglot-ensure))
            (setq-local tab-width 4)
            (setq-local c-basic-offset 4)
            (local-set-key (kbd "TAB") #'c-indent-then-complete)))

;; groovy-language-server-edt
(defvar eglot-groovy-language-server-command
  '("groovy-language-server-edt" "-data" :workspace)
  "Groovy server command template with :workspace as the project data directory.")

(defun eglot-groovy-language-server-contact (_interactive project)
  (cl-subst (eglot-project-workspace "groovy" project)
            :workspace eglot-groovy-language-server-command))

(add-to-list 'eglot-server-programs
             '((groovy-mode) . eglot-groovy-language-server-contact))
(add-hook 'groovy-mode-hook
          (lambda ()
            (eglot-ensure)
            (groovy-electric-mode t)))

(add-hook 'sql-mode-hook
          (lambda ()
            (setq-local completion-at-point-functions
                        `(,(cape-capf-super
                            #'cape-dabbrev
                            #'cape-keyword
                            #'cape-abbrev
                            #'cape-dict)))
            (local-set-key (kbd "TAB") #'completion-at-point)
            (local-set-key (kbd "C-M-i") #'indent-region-or-buffer)))

(add-to-list 'auto-mode-alist '("\\.vue\\'" . web-mode))
(add-to-list 'auto-mode-alist '("\\.[agj]sp\\'" . web-mode))
(add-to-list 'auto-mode-alist '("\\.as[cp]x\\'" . web-mode))
(add-hook 'web-mode-hook
          (lambda ()
            (setq-local web-mode-attr-indent-offset 2)
            (setq-local web-mode-code-indent-offset 2)
            (setq-local web-mode-css-indent-offset 2)
            (setq-local web-mode-markup-indent-offset 2)
            (setq-local web-mode-sql-indent-offset 2)))

;; gopls
(add-hook 'go-mode-hook #'eglot-ensure)

(keymap-set prog-mode-map "<f5>" #'recompile)
(keymap-set prog-mode-map "C-<f5>" #'compile)
(keymap-set prog-mode-map "M-<f5>" #'dape)
(keymap-set prog-mode-map "<f9>" #'dape-breakpoint-toggle)
(keymap-set prog-mode-map "C-<f9>" #'dape-breakpoint-expression)
(keymap-set prog-mode-map "M-<f9>" #'dape-breakpoint-remove-all)

(advice-add 'gdb-get-source-file :after
            (lambda ()
              (let ((win (car gdb-source-window-list)))
                (when (and (window-live-p win)
                           (buffer-file-name (window-buffer win)))
                  (select-window win)))))

(defun gud-require-gdbmi ()
  "Require a live GDB/MI session."
  (unless (and (buffer-live-p gud-comint-buffer)
               (process-live-p (get-buffer-process gud-comint-buffer))
               (eq (buffer-local-value 'gud-minor-mode gud-comint-buffer)
                   'gdbmi))
    (user-error "No active GDB/MI session")))

(defun gud-toggle-breakpoint ()
  "Toggle the breakpoint on the current line."
  (interactive)
  (let ((pos (line-beginning-position)))
    (if (seq-some (lambda (ov)
                    (or (overlay-get ov 'put-break)
                        (let ((str (overlay-get ov 'before-string)))
                          (and (stringp str)
                               (get-text-property 0 'gdb-bptno str)))))
                  (overlays-in pos pos))
        (gud-remove nil)
      (gud-break nil))))

(defun gud-delete-all-breakpoints ()
  "Delete all breakpoints."
  (interactive)
  (gud-require-gdbmi)
  (gud-basic-call "-break-delete"))

(defun gud-stop-debugging ()
  "Quit gdb; the debuggee is killed with it."
  (interactive)
  (gud-require-gdbmi)
  (gud-basic-call "-gdb-exit"))

(defun gud-repl ()
  "Select the GUD interaction buffer."
  (interactive)
  (pop-to-buffer gud-comint-buffer))

(defun gud-toggle-many-windows ()
  "Toggle the GDB/MI window layout."
  (interactive)
  (gud-require-gdbmi)
  (call-interactively #'gdb-many-windows))

(defun gud-watch-expression ()
  "Prompt for an expression to watch in GDB/MI."
  (interactive)
  (gud-require-gdbmi)
  (gud-watch t))

(defun gud-select-thread ()
  "Select the GDB threads window."
  (interactive)
  (gud-require-gdbmi)
  (select-window (gdb-display-threads-buffer)))

(defun gud-select-stack ()
  "Select the GDB stack frames window."
  (interactive)
  (gud-require-gdbmi)
  (select-window (gdb-display-stack-buffer)))

(defun gud-conditional-breakpoint ()
  "Set a conditional breakpoint at the current source line."
  (interactive)
  (gud-require-gdbmi)
  (unless buffer-file-name
    (user-error "Current buffer has no source file"))
  (let ((condition (read-string "Condition: ")))
    (when (string-empty-p (string-trim condition))
      (user-error "Empty breakpoint condition"))
    (gud-basic-call
     (format "-break-insert -c %s --source %s --line %d"
             (gdb-mi-quote condition)
             (gdb-mi-quote (file-local-name buffer-file-name))
             (line-number-at-pos nil t)))))

(keymap-set gud-minor-mode-map "<f5>" #'gud-go)
(keymap-set gud-minor-mode-map "C-<f5>" #'gud-run)
(keymap-set gud-minor-mode-map "M-<f5>" #'gud-stop-debugging)
(keymap-set gud-minor-mode-map "<f6>" #'gud-stop-subjob)
(keymap-set gud-minor-mode-map "C-<f6>" #'gud-select-thread)
(keymap-set gud-minor-mode-map "<f7>" #'gud-toggle-many-windows)
(keymap-set gud-minor-mode-map "<f8>" #'gud-print)
(keymap-set gud-minor-mode-map "C-<f8>" #'gud-repl)
(keymap-set gud-minor-mode-map "M-<f8>" #'gud-watch-expression)
(keymap-set gud-minor-mode-map "<f9>" #'gud-toggle-breakpoint)
(keymap-set gud-minor-mode-map "C-<f9>" #'gud-conditional-breakpoint)
(keymap-set gud-minor-mode-map "M-<f9>" #'gud-delete-all-breakpoints)
(keymap-set gud-minor-mode-map "<f10>" #'gud-next)
(keymap-set gud-minor-mode-map "C-<f10>" #'gud-until)
(keymap-set gud-minor-mode-map "M-<f10>" #'gud-jump)
(keymap-set gud-minor-mode-map "<f11>" #'gud-step)
(keymap-set gud-minor-mode-map "C-<f11>" #'gud-finish)
(keymap-set gud-minor-mode-map "<f12>" #'gud-select-stack)
(keymap-set gud-minor-mode-map "C-<f12>" #'gud-down)
(keymap-set gud-minor-mode-map "M-<f12>" #'gud-up)
(keymap-set gud-minor-mode-map "C-M-<pause>" #'gud-stop-subjob)

(defvar dape-active-mode-map (make-sparse-keymap))
(add-minor-mode 'dape-active-mode nil dape-active-mode-map)
(keymap-set dape-active-mode-map "<f5>" #'dape-continue)
(keymap-set dape-active-mode-map "C-<f5>" #'dape-restart)
(keymap-set dape-active-mode-map "M-<f5>" #'dape-quit)
(keymap-set dape-active-mode-map "<f6>" #'dape-pause)
(keymap-set dape-active-mode-map "C-<f6>" #'dape-select-thread)
(keymap-set dape-active-mode-map "<f7>" #'dape-many-windows)
(keymap-set dape-active-mode-map "<f8>" #'dape-evaluate-expression)
(keymap-set dape-active-mode-map "C-<f8>" #'dape-repl)
(keymap-set dape-active-mode-map "M-<f8>" #'dape-watch-dwim)
(keymap-set dape-active-mode-map "<f9>" #'dape-breakpoint-toggle)
(keymap-set dape-active-mode-map "C-<f9>" #'dape-breakpoint-expression)
(keymap-set dape-active-mode-map "M-<f9>" #'dape-breakpoint-remove-all)
(keymap-set dape-active-mode-map "<f10>" #'dape-next)
(keymap-set dape-active-mode-map "C-<f10>" #'dape-until)
(keymap-set dape-active-mode-map "<f11>" #'dape-step-in)
(keymap-set dape-active-mode-map "C-<f11>" #'dape-step-out)
(keymap-set dape-active-mode-map "M-<f11>" #'dape-restart-frame)
(keymap-set dape-active-mode-map "<f12>" #'dape-select-stack)
(keymap-set dape-active-mode-map "C-<f12>" #'dape-stack-select-down)
(keymap-set dape-active-mode-map "M-<f12>" #'dape-stack-select-up)
(keymap-set dape-active-mode-map "C-M-<pause>" #'dape-pause)

(global-set-key (kbd "C-c h") #'windmove-left)
(global-set-key (kbd "C-c j") #'windmove-down)
(global-set-key (kbd "C-c k") #'windmove-up)
(global-set-key (kbd "C-c l") #'windmove-right)

(global-set-key (kbd "M-o") #'delete-horizontal-space)
(global-set-key (kbd "C-\\") #'copy-from-above-command)
(global-set-key (kbd "M-\\") #'duplicate-dwim)
(global-set-key (kbd "C-x k") #'kill-current-buffer)

(defun kill-frame ()
  "Delete the current frame, or offer to save before exiting Emacs."
  (interactive)
  (if (or (daemonp) (cdr (visible-frame-list)))
      (delete-frame)
    (save-buffers-kill-terminal)))

(global-set-key (kbd "C-x C-c") #'kill-frame)
(global-set-key (kbd "M-p") #'goto-last-change)
(global-set-key (kbd "M-n") #'goto-last-change-reverse)
(global-set-key (kbd "<backtab>") #'other-window)

(setq-default mc/always-run-for-all t)

(defun mc/toggle-cursor-at-point ()
  "Add or remove a cursor at point."
  (interactive)
  (if multiple-cursors-mode
      (message
       "Cannot toggle cursor at point while `multiple-cursors-mode' is active")
    (let ((existing (mc/fake-cursor-at-point)))
      (if existing
          (mc/remove-fake-cursor existing)
        (mc/create-fake-cursor-at-point)))))
(add-to-list 'mc/cmds-to-run-once #'mc/toggle-cursor-at-point)
(add-to-list 'mc/cmds-to-run-once #'multiple-cursors-mode)

(global-set-key (kbd "C-c SPC") #'set-rectangular-region-anchor)
(global-set-key (kbd "C-c C-SPC") #'set-rectangular-region-anchor)
(global-set-key (kbd "C-c C-@") #'set-rectangular-region-anchor)
(global-set-key (kbd "C-c c") #'mc/edit-lines)
(global-set-key (kbd "C-c a") #'mc/edit-beginnings-of-lines)
(global-set-key (kbd "C-c e") #'mc/edit-ends-of-lines)
(global-set-key (kbd "C-c m") #'mc/mark-more-like-this-extended)
(global-set-key (kbd "C-c d") #'mc/mark-all-dwim)
(global-set-key (kbd "C-z") #'mc/toggle-cursor-at-point)
(global-set-key (kbd "C-c RET") #'multiple-cursors-mode)
(global-set-key (kbd "C-c n") #'mc/insert-numbers)
(global-set-key (kbd "C-c s") #'mc/sort-regions)

(setq-default minuet-provider 'openai-fim-compatible)
(setq-default minuet-request-timeout 10)
(setq-default minuet-auto-suggestion-throttle-delay 1.5)
(setq-default minuet-auto-suggestion-debounce-delay 0.6)

(plist-put minuet-openai-fim-compatible-options :end-point
           "https://api.deepseek.com/beta/completions")
(plist-put minuet-openai-fim-compatible-options :api-key
           (lambda () "sk-"))
(plist-put minuet-openai-fim-compatible-options :model
           "deepseek-flash")
(minuet-set-optional-options minuet-openai-fim-compatible-options
                             :max_tokens 256)
(minuet-set-optional-options minuet-openai-fim-compatible-options
                             :top_p 0.9)

(global-set-key (kbd "M-RET")
                (lambda ()
                  (interactive)
                  (unless (bound-and-true-p minuet-active-mode)
                    (minuet-show-suggestion))))

(keymap-set minuet-active-mode-map "<up>" #'minuet-previous-suggestion)
(keymap-set minuet-active-mode-map "M-p" #'minuet-previous-suggestion)
(keymap-set minuet-active-mode-map "<down>" #'minuet-next-suggestion)
(keymap-set minuet-active-mode-map "M-n" #'minuet-next-suggestion)
(keymap-set minuet-active-mode-map "M-RET" #'minuet-accept-suggestion)
(keymap-set minuet-active-mode-map "<right>" #'minuet-accept-suggestion)
(keymap-set minuet-active-mode-map "TAB" #'minuet-accept-suggestion-line)
(keymap-set minuet-active-mode-map "C-g" #'minuet-dismiss-suggestion)

(defun keyboard-quit-extended ()
  (interactive)
  (if (and (fboundp 'mc/all-fake-cursors) (mc/all-fake-cursors))
      (progn
        (mc/remove-fake-cursors)
        (message "All fake cursors cleared"))
    (keyboard-quit)))
(global-set-key (kbd "C-g") #'keyboard-quit-extended)

(setq-default custom-file (locate-user-emacs-file "custom.el"))
(when (file-exists-p custom-file)
  (load custom-file))
