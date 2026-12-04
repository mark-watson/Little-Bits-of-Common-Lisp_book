# A tiny triple store

File: `triple-store.lisp`

An RDF-style triple store with a pattern-matching query engine in about thirty lines: variables, unification against the store, and relational joins across patterns.

## The code

```lisp
;; sbcl --script triple-store.lisp (in-memory RDF triple store)

;; A store is a list of (subject predicate object) triples.
;; To keep several stores, rebind it: (let ((*store* nil)) ...)
(defvar *store* nil)

(defun add-triple (s p o)
  (push (list s p o) *store*))

(defun var-p (x)
  (and (symbolp x) (char= (char (symbol-name x) 0) #\?)))

(defun match-triple (pat triple env)
  "ENV extended so that PAT matches TRIPLE, or :FAIL."
  (when (/= (length pat) (length triple))
    (return-from match-triple :fail))
  (loop for p in pat for x in triple
        do (cond ((var-p p)
                  (let ((b (assoc p env)))
                    (cond ((null b) (push (cons p x) env))
                          ((not (equal (cdr b) x)) (return :fail)))))
                 ((not (equal p x)) (return :fail)))
        finally (return env)))

(defun query-triples (patterns &optional (store *store*) (envs '(())))
  (if (null patterns)
      (remove-duplicates envs :test #'equal) ; duplicate triples in STORE
      (query-triples
       (cdr patterns) store
       (loop for env in envs
             append
             (loop for tr in store
                   for next-env = (match-triple (car patterns) tr env)
                   unless (eq next-env :fail) collect next-env)))))

;; Demo: Knowledge graph of thinkers, occupations, and cities
(dolist (tr '((socrates :is-a :philosopher)
              (socrates :lives-in :athens)
              (plato    :is-a :philosopher)
              (plato    :lives-in :athens)
              (descartes :is-a :philosopher)
              (descartes :lives-in :paris)
              (monet    :is-a :painter)
              (monet    :lives-in :paris)
              (voltaire :is-a :writer)
              (voltaire :lives-in :paris)))
  (apply #'add-triple tr))

(format t "Knowledge base triples count: ~a~%" (length *store*))

(format t "~%Query 1: Who is a philosopher?~%")
(dolist (b (query-triples '((?who :is-a :philosopher))))
  (format t "  who: ~a~%" (cdr (assoc '?who b))))

(format t "~%Query 2: Who lives in Paris AND is a philosopher? ~
           (relational join)~%")
(dolist (b (query-triples '((?who :lives-in :paris)
                            (?who :is-a :philosopher))))
  (format t "  who: ~a~%" (cdr (assoc '?who b))))

(format t "~%Query 3: All people in Paris and their occupations:~%")
(dolist (b (query-triples '((?person :lives-in :paris)
                            (?person :is-a ?job))))
  (format t "  ~a is a ~a in Paris~%"
          (cdr (assoc '?person b))
          (cdr (assoc '?job b))))
```

## How it works

- `*store*` is a list of `(subject predicate object)` triples; `add-triple` pushes onto it. To keep several stores, rebind the special variable with `let` (see "Using it" below).
- A "variable" is any symbol whose name starts with `?` (`var-p`), a convention borrowed from SPARQL.
- `match-triple` unifies one pattern with one triple under a binding environment (an alist): a bound variable must match its binding, an unbound variable gets bound, and a literal must be `equal`. It returns the extended environment or the keyword `:fail`. The length check comes first because `loop` stops at the end of the *shorter* list: without it, the two-element pattern `(?s :knows)` would match the triple `(a :knows b)`.
- `query-triples` performs the join: it passes a *list* of environments through the pattern list. For each pattern it tries every triple against every live environment and keeps the successes. Two patterns that mention the same variable therefore act as a relational join. When the patterns run out, `remove-duplicates` drops repeated environments, so adding the same triple twice does not double the answers.
- The environments need no copying. `push` never modifies the alist it receives; it adds a new cons in front of it. Each extended environment *shares* its tail with the environment it came from, so a failed match cannot disturb other environments. Lists used this way give you a persistent data structure at no cost.

## Running it

```bash
$ sbcl --script triple-store.lisp
```

Actual output:

```text
Knowledge base triples count: 10

Query 1: Who is a philosopher?
  who: DESCARTES
  who: PLATO
  who: SOCRATES

Query 2: Who lives in Paris AND is a philosopher? (relational join)
  who: DESCARTES

Query 3: All people in Paris and their occupations:
  VOLTAIRE is a WRITER in Paris
  MONET is a PAINTER in Paris
  DESCARTES is a PHILOSOPHER in Paris
```

Query 2 shows the join: the first pattern binds `?who`, and the second pattern succeeds only where that same binding is a philosopher. Only Descartes passes. Results appear in reverse insertion order because `add-triple` uses `push`, which adds each new triple to the front of the list.

## Using it

This is the core of a small Datalog. Add recursive rules or negation-as-failure and you have a little logic language; load it with results from the SPARQL chapter and you can cache and join remote knowledge-graph data locally. For a handful of triples in a script, it is often all the "database" you need.

Because `*store*` is a special variable, a `let` gives you a scratch store that disappears when the `let` exits and leaves the global store alone. This REPL session also shows a two-hop join, where `?y` links the two patterns:

```lisp
* (let ((*store* nil))
    (add-triple 'a :knows 'b)
    (add-triple 'b :knows 'c)
    (query-triples '((?x :knows ?y) (?y :knows ?z))))
(((?Z . C) (?Y . B) (?X . A)))
```
