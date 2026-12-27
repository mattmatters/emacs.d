;;; init-folding.el --- Support code and region folding -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

(add-hook 'prog-mode-hook 'hs-minor-mode)
(add-hook 'yaml-ts-mode-hook 'hs-minor-mode)
(add-hook 'heex-ts-mode-hook 'hs-minor-mode)
(setq hs-show-indicators t)

(with-eval-after-load 'hideshow
  (define-key hs-minor-mode-map (kbd "C-c z") 'hs-cycle)
  (define-key hs-minor-mode-map (kbd "C-c Z") 'hs-toggle-all))


(provide 'init-folding)
;;; init-folding.el ends here
