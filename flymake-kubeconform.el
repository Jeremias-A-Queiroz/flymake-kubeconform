;;; flymake-kubeconform.el --- Flymake backend for Kubernetes manifests using kubeconform -*- lexical-binding: t; -*-

;; Author: Jeremias
;; Version: 0.3.1
;; Package-Requires: ((emacs "28.1"))
;; Keywords: tools, kubernetes, convenience

;;; Commentary:

;; Provides a Flymake backend for validating Kubernetes manifests
;; using `kubeconform'.
;;
;; Usage:
;;   (require 'flymake-kubeconform)
;;   M-x flymake-kubeconform-setup

;;; Code:

(require 'flymake)

(defcustom flymake-kubeconform-executable "kubeconform"
  "The kubeconform executable."
  :type 'string
  :group 'flymake)

(defcustom flymake-kubeconform-args '("-strict")
  "Additional arguments to pass to kubeconform.
'-output json' and '-' (stdin) are added automatically."
  :type '(repeat string)
  :group 'flymake)

(defcustom flymake-kubeconform-kubernetes-version nil
  "Kubernetes version to validate against (e.g., \"1.28.0\").
If nil, kubeconform uses its default version."
  :type '(choice (const :tag "Default" nil) string)
  :group 'flymake)

(defvar-local flymake-kubeconform--process nil
  "Process instance for the current buffer.")

(defun flymake-kubeconform--find-position (path msg)
  "Attempt to find the buffer position for a JSON PATH and MSG.
Returns a cons cell (START . END) of the line, or nil if not found."
  (let ((search-key nil))
    ;; Heuristic 1: Extract field name from "additional properties" error
    (if (and msg (string-match "additional properties '\\([^']+\\)' not allowed" msg))
        (setq search-key (match-string 1 msg))
      ;; Heuristic 2: Use the last part of the JSON path
      (when (and path (stringp path) (not (string-empty-p path)))
        (let ((parts (split-string path "/" t)))
          (setq search-key (car (last parts))))))

    (when search-key
      (save-excursion
        (goto-char (point-min))
        ;; Look for "key:" ignoring leading whitespace and optional YAML list markers ("- ")
        (when (re-search-forward (format "^\\s-*\\(?:-\\s-+\\)?%s:" (regexp-quote search-key)) nil t)
          (cons (line-beginning-position) (line-end-position)))))))

(defun flymake-kubeconform-backend (report-fn &rest _args)
  "Flymake backend function for kubeconform."
  (when (process-live-p flymake-kubeconform--process)
    (kill-process flymake-kubeconform--process))
  (let* ((source-buffer (current-buffer))
         (temp-buffer (generate-new-buffer " *flymake-kubeconform*"))
         ;; Build the command dynamically
         (command-args (append (list flymake-kubeconform-executable "-output" "json")
                               flymake-kubeconform-args
                               (when flymake-kubeconform-kubernetes-version
                                 (list "-kubernetes-version" flymake-kubeconform-kubernetes-version))
                               '("-"))))
    (setq flymake-kubeconform--process
          (make-process
           :name "flymake-kubeconform"
           :buffer temp-buffer
           :command command-args
           :connection-type 'pipe
           :sentinel
           (lambda (proc _event)
             (when (eq (process-status proc) 'exit)
               (unwind-protect
                   (if (with-current-buffer source-buffer (eq proc flymake-kubeconform--process))
                       (with-current-buffer temp-buffer
                         (goto-char (point-min))
                         (condition-case err
                             (let* ((json-data (json-parse-buffer :object-type 'alist :array-type 'list))
                                    (resources (alist-get 'resources json-data))
                                    (diags nil))
                               (dolist (res resources)
                                 (let ((status (alist-get 'status res))
                                       (main-msg (alist-get 'msg res))
                                       (val-errors (alist-get 'validationErrors res)))
                                   (when (member status '("statusError" "statusInvalid"))
                                     (if val-errors
                                         ;; Handle specific schema validation errors
                                         (dolist (verr val-errors)
                                           (let* ((path (alist-get 'path verr))
                                                  (msg (alist-get 'msg verr))
                                                  (pos (with-current-buffer source-buffer
                                                         (flymake-kubeconform--find-position path msg)))
                                                  (start (if pos (car pos) (with-current-buffer source-buffer (point-min))))
                                                  (end (if pos (cdr pos) (with-current-buffer source-buffer
                                                                           (save-excursion (goto-char (point-min)) (line-end-position))))))
                                             (push (flymake-make-diagnostic source-buffer start end :error (or msg main-msg)) diags)))
                                       ;; Handle general parsing errors (no specific path)
                                       (push (flymake-make-diagnostic
                                              source-buffer
                                              (with-current-buffer source-buffer (point-min))
                                              (with-current-buffer source-buffer
                                                (save-excursion (goto-char (point-min)) (line-end-position)))
                                              :error
                                              (or main-msg "Unknown validation error"))
                                             diags)))))
                               (funcall report-fn (nreverse diags)))
                           (error
                            (funcall report-fn :panic :explanation (error-message-string err))))))
                 (kill-buffer temp-buffer))))))
    (process-send-region flymake-kubeconform--process (point-min) (point-max))
    (process-send-eof flymake-kubeconform--process)))

;;;###autoload
(defun flymake-kubeconform-setup ()
  "Setup Flymake kubeconform backend for the current buffer."
  (interactive)
  (add-hook 'flymake-diagnostic-functions #'flymake-kubeconform-backend nil t)
  (unless flymake-mode
    (flymake-mode 1))
  (flymake-start)
  (message "Flymake: kubeconform backend enabled."))

(provide 'flymake-kubeconform)
;;; flymake-kubeconform.el ends here
