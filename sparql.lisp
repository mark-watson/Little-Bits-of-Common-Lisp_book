;; sbcl --script sparql.lisp   (needs Quicklisp + curl)
#-quicklisp (load "~/quicklisp/setup.lisp")
(ql:quickload :com.inuoe.jzon :silent t)

(defun sparql (endpoint query)
  "Returns a list of rows, each row an alist of (variable . value),
with variables in SELECT order. Unbound variables are omitted."
  (let* ((cmd (list "curl" "-s" "--max-time" "30" "-G" endpoint
                    "-H" "Accept: application/sparql-results+json"
                    "-A" "sparql.lisp/1.0 (Common Lisp example)"
                    "--data-urlencode"
                    (concatenate 'string "query=" query)))
         (raw (uiop:run-program cmd :output :string))
         (json (handler-case (com.inuoe.jzon:parse raw)
                 (error ()
                   (error "SPARQL reply is not JSON: ~a"
                          (subseq raw 0 (min 200 (length raw)))))))
         (results (and (hash-table-p json) (gethash "results" json))))
    (unless results
      (error "SPARQL: ~a"
             (or (and (hash-table-p json) (gethash "message" json))
                 "no results in reply")))
    (let ((vars (gethash "vars" (gethash "head" json))))
      (map 'list
           (lambda (row)
             (loop for var across vars
                   for b = (gethash var row)
                   when b collect (cons var (gethash "value" b))))
           (gethash "bindings" results)))))

(defun dbpedia (query)
  (sparql "https://dbpedia.org/sparql" query))

(defun wikidata (query)
  (sparql "https://query.wikidata.org/sparql" query))

(print (dbpedia
        "SELECT ?birth WHERE { dbr:Bill_Gates dbo:birthDate ?birth }"))
(print (wikidata
        (concatenate
         'string
         "SELECT ?label WHERE { "
         "wd:Q5284 rdfs:label ?label FILTER(LANG(?label) = \"en\") }")))
