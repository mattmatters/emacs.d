;;; init-yaml.el --- Support Yaml files -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

(add-auto-mode 'yaml-ts-mode "\\.ya?ml\\.erb\\'")
(add-hook 'yaml-ts-mode-hook 'goto-address-prog-mode)


(provide 'init-yaml)
;;; init-yaml.el ends here
