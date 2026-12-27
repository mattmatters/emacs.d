;;; init-terraform.el --- Work with Terraform configurations -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

;;; Terraform

(when (maybe-require-package 'terraform-mode)
  ;; TODO: find/write a replacement for company-terraform
  (with-eval-after-load 'terraform-mode
    ;; I find formatters based on "reformatter" to be more reliable
    ;; so I redefine `terraform-format-on-save-mode' here.
    (when (maybe-require-package 'reformatter)
      (reformatter-define terraform-format
        :program (or (m/executable-find "tofu") "terraform") :args '("fmt" "-")))
    (add-hook 'terraform-mode-hook
              (lambda () (local-set-key (kbd "C-c f") #'terraform-format-buffer))))
  )

;; tofu-ls needs to know which files are tfvars
(define-derived-mode m/tfvars-mode terraform-mode "Tfvars")
(add-to-list 'auto-mode-alist '("\\.tfvars\\'" . m/tfvars-mode))
(add-to-list 'auto-mode-alist '("\\.tofu\\'" . terraform-mode))

;; mise use -g aqua:opentofu/tofu-ls
(add-hook 'terraform-mode-hook 'eglot-ensure)
(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs
               '(((m/tfvars-mode :language-id "opentofu-vars")
                  (terraform-mode :language-id "opentofu"))
                 . ("tofu-ls" "serve"))))

(provide 'init-terraform)
;;; init-terraform.el ends here
