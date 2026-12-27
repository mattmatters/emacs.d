;;; init-javascript.el --- Support for Javascript and derivatives -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

(maybe-require-package 'json-mode)
(maybe-require-package 'js2-mode)
(maybe-require-package 'add-node-modules-path)


;;; Basic js-mode setup

(add-to-list 'auto-mode-alist '("\\.\\(m?js\\|es6\\)\\(\\.erb\\)?\\'" . js-mode))

(with-eval-after-load 'js
  (sanityinc/major-mode-lighter 'js-mode "JS")
  (sanityinc/major-mode-lighter 'js-jsx-mode "JSX"))

(setq-default js-indent-level 2)
(add-hook 'js-mode-hook 'add-node-modules-path)


;;; Basic typescript-mode setup

(setq-default typescript-indent-level 2)
(add-hook 'typescript-ts-base-mode-hook 'add-node-modules-path)


;; js2-mode

;; Change some defaults: customize them to override
(setq-default js2-bounce-indent-p nil)
(with-eval-after-load 'js2-mode
  ;; Disable js2 mode's syntax error highlighting by default...
  (setq-default js2-mode-show-parse-errors nil
                js2-mode-show-strict-warnings nil)
  ;; ... but enable it if flycheck can't handle javascript
  (autoload 'flycheck-get-checker-for-buffer "flycheck")
  (defun sanityinc/enable-js2-checks-if-flycheck-inactive ()
    (unless (flycheck-get-checker-for-buffer)
      (setq-local js2-mode-show-parse-errors t)
      (setq-local js2-mode-show-strict-warnings t)
      (when (derived-mode-p 'js-mode)
        (js2-minor-mode 1))))
  (add-hook 'js-mode-hook 'sanityinc/enable-js2-checks-if-flycheck-inactive)
  (add-hook 'js2-mode-hook 'sanityinc/enable-js2-checks-if-flycheck-inactive)
  (js2-imenu-extras-setup))

(add-to-list 'interpreter-mode-alist (cons "node" 'js2-mode))

(with-eval-after-load 'js2-mode
  (sanityinc/major-mode-lighter 'js2-mode "JS2")
  (sanityinc/major-mode-lighter 'js2-jsx-mode "JSX2"))


(require 'derived)
(when (executable-find "rg")
  (maybe-require-package 'xref-js2)
  (setq-default xref-js2-search-program 'rg)

  (defun sanityinc/enable-xref-js2 ()
    (add-hook 'xref-backend-functions #'xref-js2-xref-backend nil t))

  (let ((base-mode (if (fboundp 'js-base-mode) 'js-base-mode 'js-mode)))
    (with-eval-after-load 'js
      (add-hook (derived-mode-hook-name base-mode) 'sanityinc/enable-xref-js2)
      (define-key js-mode-map (kbd "M-.") nil)
      (when (boundp 'js-ts-mode-map)
        (define-key js-ts-mode-map (kbd "M-.") nil))))
  (with-eval-after-load 'js2-mode
    (define-key js2-mode-map (kbd "M-.") nil)))



;; Per-project tools

(defvar m/js-formatters
  '(("oxfmt" "\\`\\(\\.oxfmtrc\\.jsonc?\\|oxfmt\\.config\\.m?ts\\)\\'" "--stdin-filepath")
    ("biome" "\\`\\.?biome\\.jsonc?\\'" "format" "--stdin-file-path")
    ("prettier" "\\`\\(\\.prettierrc\\|prettier\\.config\\.\\)" "--stdin-filepath"))
  "List of (PROGRAM CONFIG-FILE-REGEXP . ARGS), with the file name added after ARGS.")

(defvar m/js-linters
  '(("oxlint" "\\`\\(\\.oxlintrc\\.jsonc?\\|oxlint\\.config\\.m?ts\\)\\'" "--lsp")
    ("biome" "\\`\\.?biome\\.jsonc?\\'" "lsp-proxy"))
  "List of (PROGRAM CONFIG-FILE-REGEXP . ARGS) for running linters as language servers.")

(defun m/js-bin (program)
  (when-let* ((file (concat "node_modules/.bin/" program))
              (dir (locate-dominating-file default-directory file)))
    (expand-file-name file dir)))

(defun m/js-tool (tools)
  "Return (NAME PROGRAM DIRECTORY . ARGS) for the one of TOOLS this file uses.
The nearest config file decides which one.  In a monorepo the program
itself may be installed further up, so that is looked up separately.
PROGRAM is nil if the tool is configured but not installed."
  (let* ((configured-in (lambda (dir)
                          (seq-find (lambda (tool) (directory-files dir nil (nth 1 tool) t))
                                    tools)))
         (dir (locate-dominating-file default-directory configured-in))
         (tool (if dir
                   (funcall configured-in dir)
                 (seq-find (lambda (tool) (m/js-bin (car tool))) tools))))
    (when tool
      `(,(car tool) ,(m/js-bin (car tool)) ,(expand-file-name (or dir default-directory))
        ,@(cddr tool)))))


;; Formatter

(defun m/js-formatter ()
  (pcase (m/js-tool m/js-formatters)
    ('nil (user-error "No oxfmt, biome or prettier found for this file"))
    (`(,name nil ,dir . ,_) (user-error "%s is configured in %s but not installed"
                                        name (abbreviate-file-name dir)))
    (`(,_ . ,formatter) formatter)))

(reformatter-define js-format
  :program (car (m/js-formatter))
  :args (append (cddr (m/js-formatter)) (list (or (buffer-file-name) input-file)))
  :working-directory (cadr (m/js-formatter)))

(dolist (hook '(js-base-mode-hook typescript-ts-base-mode-hook))
  (add-hook hook (lambda () (local-set-key (kbd "C-c f") #'js-format-buffer))))


;; Language servers

;; oxlint, biome and TypeScript come from each project's node_modules.  These
;; two are global, and are silently skipped if missing:
;;   mise use -g npm:typescript-language-server pipx:rassumfrassum

(defun m/js-type-server ()
  "TypeScript 7 has its own language server, older versions need a separate one."
  (when-let* ((dir (locate-dominating-file default-directory "node_modules/typescript/package.json")))
    (let ((tsserver (expand-file-name "node_modules/typescript/lib/tsserver.js" dir)))
      (if (file-exists-p tsserver)
          (when-let* ((server (m/executable-find "typescript-language-server")))
            `(,server "--stdio" :initializationOptions (:tsserver (:path ,tsserver))))
        (list (expand-file-name "node_modules/.bin/tsc" dir) "--lsp" "--stdio")))))

;; rass 0.3.5 doesn't show type errors with TypeScript 7.  Fixed on its main
;; branch, so once there's a newer release, mise upgrade pipx:rassumfrassum
;; https://github.com/joaotavora/rassumfrassum/issues/66
(defun m/js-server-command (&rest _)
  "Combine the project's type checker and linter using rass."
  (let ((types (m/js-type-server))
        (linter (pcase (m/js-tool m/js-linters)
                  (`(,_ ,(and program (pred stringp)) ,_ . ,args) (cons program args))))
        (rass (m/executable-find "rass")))
    (if (and types linter rass)
        `(,rass "--" ,@(seq-take-while #'stringp types) "--" ,@linter
                ,@(seq-drop-while #'stringp types))
      (or types linter))))

(defun m/js-maybe-eglot ()
  (when (m/js-server-command)
    (eglot-ensure)))

(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs
               '(((js-ts-mode :language-id "javascript")
                  (tsx-ts-mode :language-id "typescriptreact")
                  (typescript-ts-mode :language-id "typescript"))
                 . m/js-server-command)))

(with-eval-after-load 'flycheck
  (setq-default flycheck-disabled-checkers
                (cons 'javascript-oxlint (default-value 'flycheck-disabled-checkers))))

;; mise sets `exec-path' in `after-change-major-mode-hook', so look for servers after that
(dolist (hook '(js-ts-mode-hook typescript-ts-base-mode-hook))
  (add-hook hook (lambda ()
                   (add-hook 'after-change-major-mode-hook 'm/js-maybe-eglot 90 t))))

;; Run and interact with an inferior JS via js-comint.el

(when (maybe-require-package 'js-comint)
  (setq js-comint-program-command "node")

  (defvar inferior-js-minor-mode-map (make-sparse-keymap))
  (define-key inferior-js-minor-mode-map "\C-x\C-e" 'js-send-last-sexp)
  (define-key inferior-js-minor-mode-map "\C-cb" 'js-send-buffer)

  (define-minor-mode inferior-js-keys-mode
    "Bindings for communicating with an inferior js interpreter."
    :init-value nil :lighter " InfJS" :keymap inferior-js-minor-mode-map)

  (dolist (hook '(js2-mode-hook js-mode-hook))
    (add-hook hook 'inferior-js-keys-mode)))


(provide 'init-javascript)
;;; init-javascript.el ends here
