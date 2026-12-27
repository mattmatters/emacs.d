;;; init-python.el --- Python editing -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

;; I use nix + direnv instead of virtualenv/pyenv/pyvenv, and it is an
;; approach which extends to other languages too. I recorded a
;; screencast about this: https://www.youtube.com/watch?v=TbIHRHy7_JM


(setq auto-mode-alist
      (append '(("SConstruct\\'" . python-mode)
                ("SConscript\\'" . python-mode))
              auto-mode-alist))

(setq python-shell-interpreter "python3")

(require-package 'pip-requirements)

(defun m/ruff-executable ()
  "Return the project's own ruff if it has one, else the one on `exec-path'."
  (if-let* ((root (locate-dominating-file default-directory ".venv/bin/ruff")))
      (expand-file-name ".venv/bin/ruff" root)
    ;; mise's shims exist everywhere but fail in projects that don't set a version
    (let ((exec-path (seq-remove (lambda (dir)
                                   (and dir (string-suffix-p "/mise/shims" (directory-file-name dir))))
                                 exec-path)))
      (executable-find "ruff"))))

(defun m/ruff-server-command (&rest _)
  (list (or (m/ruff-executable) "ruff") "server"))

(defun m/ruff-maybe-eglot ()
  (when (m/ruff-executable)
    (eglot-ensure)))

(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs '(python-base-mode . m/ruff-server-command)))

(with-eval-after-load 'flycheck
  (setq-default flycheck-disabled-checkers
                (cons 'python-ruff (default-value 'flycheck-disabled-checkers))))

;; mise sets `exec-path' in `after-change-major-mode-hook', so look for ruff after that
(add-hook 'python-base-mode-hook
          (lambda ()
            (add-hook 'after-change-major-mode-hook 'm/ruff-maybe-eglot 90 t)))

(maybe-require-package 'ruff-format)
(defvar ruff-fix-command "ruff" "Ruff executable for `ruff-fix-on-save-mode'.")
(reformatter-define ruff-fix
  :program ruff-fix-command
  :args (list "check" "--fix-only" "--stdin-filename" (or (buffer-file-name) input-file))
  :lighter " RuffFix")

(when (maybe-require-package 'toml-mode)
  (add-to-list 'auto-mode-alist '("\\(poetry\\|uv\\)\\.lock\\'" . toml-mode)))

(when (maybe-require-package 'reformatter)
  (reformatter-define black :program "black" :args '("-")))

(with-eval-after-load 'project
  (add-to-list 'project-vc-extra-root-markers "pyproject.toml"))
(with-eval-after-load 'projectile
  (add-to-list 'projectile-project-root-files "pyproject.toml"))

(provide 'init-python)
;;; init-python.el ends here
