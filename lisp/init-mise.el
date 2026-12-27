;;; init-mise.el --- Integrate with mise -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

(when (maybe-require-package 'mise)
  (add-hook 'after-init-hook #'global-mise-mode))
;; mise's shims exist everywhere but fail in projects that don't set a version
(defun m/executable-find (program)
  "Like `executable-find', but ignore mise's shims."
  (let ((exec-path (seq-remove (lambda (dir)
                                 (and dir (string-suffix-p "/mise/shims" (directory-file-name dir))))
                               exec-path)))
    (executable-find program)))

(provide 'init-mise)

;;; init-mise.el ends here
