# Querying knowledge graphs with SPARQL

File: `sparql.lisp`

DBpedia and Wikidata are large public knowledge graphs, and both answer SPARQL queries over HTTP. This program turns a query string into a list of Lisp association lists.

## The code

```lisp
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
```

## How it works

The shape of the result comes from one example. This query asks DBpedia for two people and an `OPTIONAL` death date. Actual output in a REPL after loading the file:

```lisp
* (dbpedia "SELECT ?name ?birth ?death WHERE {
              VALUES ?p { dbr:Alan_Turing dbr:Bill_Gates }
              ?p foaf:name ?name ; dbo:birthDate ?birth .
              OPTIONAL { ?p dbo:deathDate ?death } }")
((("name" . "Alan Turing") ("birth" . "1912-06-23") ("death" . "1954-06-07"))
 (("name" . "Bill Gates") ("birth" . "1955-10-28")))
```

Two things matter once a query has several variables: each row should list its columns in the order you wrote them in `SELECT`, and a variable that `OPTIONAL` leaves unbound (Bill Gates has no `death`) should simply be absent. The code is built around those two requirements:

- The request is a GET with the query URL-encoded by `--data-urlencode`, plus an `Accept` header that asks for the standard JSON results format. Some endpoints, Wikidata in particular, ask clients to send a descriptive `User-Agent` (`-A`). `--max-time 30` stops a slow endpoint from hanging the call.
- In the JSON results format, `head.vars` lists the query's variables in `SELECT` order, and each solution in `results.bindings` maps variable names to binding objects; a binding's `value` key holds the lexical form. The inner `loop` walks `vars` (not the hash table, whose key order is unspecified), so each row lists its columns in `SELECT` order. An unbound variable has no entry in the solution, and `when b` drops it from that row.
- `curl -s` does not fail on HTTP errors, so a bad query comes back as an error body rather than results. If that body is not JSON (DBpedia, for one, answers a syntax error in plain text), the `handler-case` signals `SPARQL reply is not JSON: ...` with the start of the body; if it is JSON without a `results` key, the function signals its `message`. Either way you see the endpoint's own diagnosis instead of a misleading empty list. A query with a typo shows the first case:

```lisp
* (dbpedia "SELECT ?x WHERE { this is bad }")
;; error: SPARQL reply is not JSON: Virtuoso 37000 Error SP030:
;;        SPARQL compiler, line 1: syntax error at 'this' before 'is'
```

- `dbpedia` and `wikidata` are one-line wrappers that call `sparql` with each endpoint.

## Running it

```bash
$ sbcl --script sparql.lisp
```

The first query asks DBpedia for Bill Gates's birth date and prints a one-row, one-column result:

```text
((("birth" . "1955-10-28")))
```

The second asks Wikidata for the English label of the entity `wd:Q5284` (Bill Gates). Actual output:

```text
((("label" . "Bill Gates")))
```

## Using it

Knowledge graphs add precise facts to the text sources used elsewhere in this book: SPARQL returns exact, citable values rather than snippets. Try asking DBpedia for a topic's abstract (`dbo:abstract`), or use Wikidata's `wdt:` properties to follow relationships. The triple-store chapter later in the book builds a small version of the same idea (pattern matching with variables) over in-memory data.
