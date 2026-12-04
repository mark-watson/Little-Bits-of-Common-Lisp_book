;; sbcl --script ollama.lisp   (needs Quicklisp + local Ollama)
#-quicklisp (load "~/quicklisp/setup.lisp")
(ql:quickload :com.inuoe.jzon :silent t)

(defun ollama (prompt &optional (model "qwen3.5:4b"))
  (let* ((fmt
          (concatenate
           'string
           "{\"model\":~a,\"prompt\":~a,"
           "\"stream\":false,\"think\":false}"))
         (body (format nil fmt
                       (com.inuoe.jzon:stringify model)
                       (com.inuoe.jzon:stringify prompt)))
         (j (com.inuoe.jzon:parse
             (uiop:run-program
              (list "curl" "-s" "--max-time" "300"
                    "http://localhost:11434/api/generate"
                    "-d" body)
              :output :string))))
    (or (gethash "response" j)
        (error "Ollama: ~a"
               (or (gethash "error" j) "no response in reply")))))

(print (ollama "what is 1 + 10?"))
