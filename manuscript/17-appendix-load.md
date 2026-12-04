{appendix}

# Loading every example into one REPL

File: `load.lisp`

Fifteen of the sixteen example programs end with demo calls (`osascript.lisp` keeps its examples in comments, and `load.lisp` is the seventeenth file). Demos help when you run a script but get in the way when you want every definition in one REPL. `load.lisp` reads each file form by form and `eval`s only the definition forms.

## The code

```lisp
;; (load "load.lisp") then (help): loads definitions from every file,
;; skipping the example calls at the bottom of each file.
#-quicklisp (load "~/quicklisp/setup.lisp")

(let ((dir (directory-namestring
            (or *load-truename* *default-pathname-defaults*))))
  (dolist (f (directory (merge-pathnames "*.lisp" dir)))
    (unless (equal (pathname-name f) "load")
      (with-open-file (s f)
        (let ((*package* (find-package :cl-user)))
          (loop for form = (read s nil s) until (eq form s)
                when (and (consp form)
                          (member (car form)
                                  '(defun defmacro defstruct defclass
                                    defgeneric defmethod defvar
                                    defparameter defconstant defpackage
                                    in-package require load
                                    ql:quickload)))
                  do (eval form)))))))

(defparameter *help*
  '(("apple-system-model.lisp")
    ("(apple-fm \"what is 1 + 10?\")"
     "on-device Apple model via `fm`")
    ("gemini.lisp")
    ("(gemini \"hi\" [model])"
     "Google Gemini (GOOGLE_API_KEY)")
    ("ollama.lisp")
    ("(ollama \"hi\" [model])"
     "local Ollama model")
    ("sparql.lisp")
    ("(sparql endpoint \"SELECT ...\")"
     "SPARQL query -> rows of (var . value)")
    ("(dbpedia \"SELECT ...\")"
     "query DBpedia")
    ("(wikidata \"SELECT ...\")"
     "query Wikidata")
    ("lightpanda.lisp")
    ("(lightpanda url [\"markdown\"])"
     "JS-rendered page via Lightpanda")
    ("(links html)"
     "href strings in an HTML string")
    ("(decode-amp string)"
     "replace &amp; with &")
    ("webscraping.lisp")
    ("(fetch url)"
     "fetch and parse a page (plump DOM)")
    ("(text node)"
     "plain text of a plump node")
    ("(clean string)"
     "trim spaces, collapse blank lines")
    ("(headers url)"
     "h1-h6 texts of a page")
    ("(page-text url)"
     "readable plain text of a page")
    ("(dom url-or-dom)"
     "fetch a URL, or pass a parsed DOM through")
    ("search.lisp")
    ("(esearch \"query\" [n])"
     "Exa search -> (title url text)")
    ("(bsearch \"query\" [n])"
     "Brave search -> (title url text)")
    ("(curl-json header &rest curl-args)"
     "run curl, parse JSON reply")
    ("(results items text-key)"
     "hits -> (title url text) lists")
    ("(api-key \"ENV_VAR\")"
     "read an env var or signal an error")
    ("(unescape string)"
     "decode common HTML entities")
    ("osascript.lisp")
    ("(osascript \"return 1 + 10\")"
     "run AppleScript, return stdout")
    ("(mail-unread-count)"
     "Mail inbox unread count")
    ("(get-todays-events)"
     "today's Calendar event titles")
    ("(add-reminder \"Buy milk\")"
     "add a Reminders item")
    ("(send-imessage \"+1555...\" \"Hi\")"
     "send an iMessage")
    ("(read-recent-imessages 3)"
     "recent iMessages as JSON")
    ("(safari-login url user password)"
     "fill and submit a Safari login form")
    ("symbolic-math.lisp  (p = (poly 3 -1 5) is 3x^2 - x + 5)")
    ("(poly 3 -1 5)"
     "polynomial from coefficients")
    ("(normalize terms)"
     "combine like terms, sort")
    ("(p+ p q ...) (p- p q) (p* p q)"
     "add / subtract / multiply polynomials")
    ("(scale p 2)"
     "multiply by a constant")
    ("(degree p) (evaluate p 2)"
     "degree / value at x")
    ("(deriv p [n])"
     "nth derivative")
    ("(integ p [n])"
     "nth antiderivative (no +C)")
    ("(bound :pi)"
     "bound -> float (numbers, :pi, :e)")
    ("(definite p 0 1)"
     "definite integral from a to b (exact for rationals)")
    ("(critical-point-p p 1/6)"
     "is p'(x) = 0 ?")
    ("(->string p)"
     "p as text: 3x^2 - x + 5")
    ("(integral->string p 0 1)"
     "integral as text")
    ("bayes.lisp")
    ("(bayes-update dist evidence l-fn)"
     "Bayes update -> normalized posterior alist")
    ("(bayes-normalize dist)"
     "normalize alist probabilities to sum to 1.0")
    ("(map-hypothesis dist)"
     "maximum a posteriori (MAP) hypothesis pair")
    ("triple-store.lisp")
    ("(add-triple s p o)"
     "add (s p o) triple to store")
    ("(query-triples patterns [store])"
     "query graph via pattern match & relational join")
    ("(match-triple pattern triple env)"
     "unify one pattern with one triple -> env or :fail")
    ("(var-p x)"
     "is x a ?variable symbol")
    ("autograd.lisp")
    ("(val number)"
     "wrap scalar in autograd computation node")
    ("(v+ a b) (v* a b) (v-relu a)"
     "autograd scalar math operations")
    ("(backward root)"
     "reverse-mode automatic differentiation backprop")
    ("(zero-grad root)"
     "reset every gradient in the graph to 0.0")
    ("(topo-sort root)"
     "graph nodes, root first (reverse topological order)")
    ("bm25.lisp")
    ("(tokenize text)"
     "extract alphanumeric lowercase tokens")
    ("(bm25-search corpus query)"
     "Okapi BM25 ranked document retrieval")
    ("hopfield.lisp")
    ("(hopfield-train patterns size)"
     "Hebbian training -> 2D weight matrix")
    ("(hopfield-recall w input [max-sweeps])"
     "recall until stable -> state, sweeps used")
    ("(hopfield-energy w state)"
     "Lyapunov energy function")
    ("(show-pattern pat [width])"
     "render bipolar pattern as #/. grid")
    ("vector-store.lisp")
    ("(make-vector-store)"
     "create in-memory dense vector store")
    ("(store-add store id text vec)"
     "add labeled vector to store")
    ("(store-search store qvec [k])"
     "top-K nearest neighbors by cosine similarity")
    ("(v-dot a b)"
     "dot product of two vectors")
    ("(v-norm a)"
     "Euclidean norm of a vector")
    ("(v-cosine a b)"
     "cosine similarity between vectors")
    ("summarizer.lisp")
    ("(summarize text [n])"
     "extractive text summarization (top-N sentences)")
    ("(words text) (split-sentences text)"
     "NLP tokenization and sentence segmentation")
    ("load.lisp")
    ("(help [filter])"
     "print this list (optionally filtered by string)")))

(defun help (&optional filter)
  (let ((filter (and filter (string filter))))
    (dolist (h *help*)
      (if (cdr h)
          (when (or (null filter)
                    (search filter (first h) :test #'char-equal)
                    (and (second h)
                         (search filter (second h) :test #'char-equal)))
            (format t "  ~34a ; ~a~%" (first h) (second h)))
          (when (null filter)
            (format t "~a~%" (first h))))))
  (values))
```

## How it works

- The loader finds its own directory with `*load-truename*`, visits every `.lisp` file except itself, and reads forms with `(read s nil s)`, a classic idiom that uses the stream itself as the end-of-file marker.
- It evaluates only forms whose `car` is on the whitelist (`defun`, `defmacro`, `defstruct`, `defclass`, `defmethod`, `defvar`, `defparameter`, ...). The book's files use a few of these, but the full set keeps the loader working when you add your own files to the directory. It skips top-level demo calls, which is why each file can end in demos and still load as a library.
- Binding `*package*` to `cl-user` during reads makes symbols read the same way no matter which package the REPL is in.
- `*help*` is a data-driven catalog: one-element lists are section headers (file names), and two-element lists hold a call signature and a description.
- `help` prints everything, or only rows that match a filter string (case-insensitive, against both signature and description), and returns `(values)` (no value) to keep REPL output tidy.

## Running it

```lisp
* (load "load.lisp")
* (help "search")
  (esearch "query" [n])              ; Exa search -> (title url text)
  (bsearch "query" [n])              ; Brave search -> (title url text)
  (bm25-search corpus query)         ; Okapi BM25 ranked document retrieval
  (store-search store qvec [k])      ; top-K nearest neighbors by cosine similarity
```

The filter is a plain substring match, so `(help "search")` finds both the web-search APIs and the two local retrieval engines. `(help)` with no argument prints the whole catalog grouped by file.

## Using it

Load everything once, then mix the chapters in a single session. For example, rank documents with BM25 and summarize the hits, using two chapters with no extra code (real transcript):

```lisp
* (defparameter *corpus*
    '("Common Lisp is a general-purpose programming language with powerful macros."
      "Python is an interpreted language known for data science and machine learning."
      "Deep learning models require automatic differentiation and gradient optimization."))
*CORPUS*
* (summarize (format nil "~{~a ~}" (mapcar #'second (bm25-search *corpus* "learning"))) 1)
("Deep learning models require automatic differentiation and gradient optimization.")
```

Other one-liners to try: `(summarize (page-text url) 3)`, or `(backward e)` after you build a graph with `v+` and `v*`. The selective-`eval` trick works for your own script collections too: it turns a directory of runnable programs into a library without editing the files.
