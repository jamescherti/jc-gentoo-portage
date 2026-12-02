;;; .emacs-native-comp-settings.el --- Native compilation compiler and linker options -*- lexical-binding: t -*-

;; Copyright (C) 2022-2026 James Cherti | https://www.jamescherti.com/contact/

;; Author: James Cherti <https://www.jamescherti.com/contact/>
;; Version: 0.9.9
;; URL: https://github.com/jamescherti/jc-gentoo-portage
;; Keywords: convenience
;; Package-Requires: ((emacs "24.1"))
;; SPDX-License-Identifier: MIT

;; Permission is hereby granted, free of charge, to any person obtaining a copy
;; of this software and associated documentation files (the "Software"), to deal
;; in the Software without restriction, including without limitation the rights
;; to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
;; copies of the Software, and to permit persons to whom the Software is
;; furnished to do so, subject to the following conditions:

;; The above copyright notice and this permission notice shall be included in
;; all copies or substantial portions of the Software.

;; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
;; IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
;; FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
;; AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
;; LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
;; OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
;; SOFTWARE.

;;; Commentary:

;; Configure native compilation compiler and linker options for Emacs:
;; - native-comp-compiler-options
;; - native-comp-driver-options
;;
;; This tunes native Lisp compilation for faster execution and smaller generated
;; binaries while caching the detected CPU architecture so GCC is only queried
;; once instead of on every startup.

;;; Code:

(defvar my-auto-detect-cpu-architecture t)

(defvar my-cpu-architecture-cache-file (locate-user-emacs-file
                                        "cpu-arch.cache")
  "File path to persist the detected CPU architecture.")

(defun my-get-cpu-architecture ()
  "Return the CPU architecture detected via GCC target help output.
The detected value is returned as a string.
If GCC is not available or no architecture information can be
extracted, the function returns nil.
The result is cached to `my-cpu-architecture-cache-file' to avoid
subsequent GCC invocations."
  (let ((cache-file (expand-file-name my-cpu-architecture-cache-file)))
    (if (file-readable-p cache-file)
        ;; This forces Emacs to read and write the exact internal byte
        ;; representation of the text without attempting any implicit encoding
        ;; or decoding conversions.
        (let ((coding-system-for-read 'utf-8-emacs)
              ;; Prevent Emacs from trying to guess the file encoding based on
              ;; the filename or extension, forcing it to respect
              ;; coding-system-for-read.
              (file-coding-system-alist nil))
          (with-temp-buffer
            (insert-file-contents cache-file)
            (goto-char (point-min))
            (read (current-buffer))))
      (when (executable-find "gcc")
        (with-temp-buffer
          ;; Run the subprocess from the temporary directory so it can start
          ;; even if the buffer's working directory has been deleted.
          (let* ((default-directory temporary-file-directory)
                 (exit-code (call-process "gcc" nil t nil "-march=native"
                                          "-Q" "--help=target")))
            (when (zerop exit-code)
              (goto-char (point-min))
              (when (re-search-forward
                     "^[[:space:]]*-march=[[:space:]]+\\([^[:space:]]+\\)" nil t)
                (let ((arch (match-string 1)))
                  (make-directory (file-name-directory cache-file) t)
                  (with-temp-buffer
                    (prin1 arch (current-buffer))
                    ;; Force Emacs to read and write the exact internal byte
                    ;; representation of the text without attempting any
                    ;; implicit encoding or decoding conversions.
                    (let ((coding-system-for-write 'utf-8-emacs)
                          (write-region-annotate-functions nil)
                          (write-region-post-annotation-function nil))
                      (let ((inhibit-quit t))
                        (write-region (point-min) (point-max)
                                      cache-file nil
                                      'silent))))
                  arch)))))))))

(setq native-comp-speed 2
      native-comp-compiler-options '("-O2" "-g0")
      native-comp-driver-options '("-Wl,-z,pack-relative-relocs"
                                   "-Wl,-O2" "-Wl,--as-needed"))

;; Auto detect the CPU architecture
(when my-auto-detect-cpu-architecture
  (when-let* ((cpu-architecture (my-get-cpu-architecture)))
    (add-to-list 'native-comp-compiler-options
                 (format "-march=%s" cpu-architecture))
    (add-to-list 'native-comp-compiler-options
                 (format "-mtune=%s" cpu-architecture))))

;; Local variables:
;; byte-compile-warnings: (not free-vars)
;; End:

;;; .emacs-native-comp-settings.el ends here
