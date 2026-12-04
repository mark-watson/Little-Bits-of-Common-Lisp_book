# Calling Google Gemini

File: `gemini.lisp`

This program calls Google's Gemini API and parses the JSON reply in about thirty-five lines, including error handling and the demo call.

## The code

```lisp
;; sbcl --script gemini.lisp   (needs Quicklisp + GOOGLE_API_KEY)
#-quicklisp (load "~/quicklisp/setup.lisp")
(ql:quickload :com.inuoe.jzon :silent t)

(defun gemini (prompt &optional (model "gemini-3.5-flash-lite"))
  (let* ((base
          "https://generativelanguage.googleapis.com/v1beta/models/")
         (url (format nil "~a~a:generateContent" base model))
         (key (or (uiop:getenv "GOOGLE_API_KEY")
                  (error "GOOGLE_API_KEY is not set")))
         (body (format nil
                       "{\"contents\":[{\"parts\":[{\"text\":~a}]}]}"
                       (com.inuoe.jzon:stringify prompt)))
         (j (com.inuoe.jzon:parse
             (uiop:run-program
              ;; -K - reads curl options from stdin, keeping the key
              ;; out of the process table (ps)
              (list "curl" "-s" "--max-time" "60" "-K" "-" url
                    "-H" "Content-Type: application/json"
                    "-d" body)
              :input (make-string-input-stream
                      (format nil "header = \"x-goog-api-key: ~a\"~%"
                              key))
              :output :string)))
         (candidates (gethash "candidates" j)))
    (unless candidates
      (error "Gemini: ~a"
             (let ((e (gethash "error" j)))
               (if e (gethash "message" e) "no candidates in reply"))))
    (gethash "text"
             (aref (gethash "parts"
                            (gethash "content" (aref candidates 0)))
                   0))))

(print (gemini "what is 1 + 10?"))
```

## How it works

- `#-quicklisp` reads as "if Quicklisp is not loaded": run as a script, the file loads `~/quicklisp/setup.lisp` first. With this idiom the same file works both as a script and in a REPL that already has Quicklisp.
- `com.inuoe.jzon` is a fast JSON library. `jzon:parse` turns JSON into hash tables and vectors; `jzon:stringify` turns a Lisp string into an escaped JSON string literal.
- `format` builds the request body, and `jzon:stringify` escapes the prompt. Pasting user text into JSON by hand breaks on the first quote or backslash in the prompt; the one `stringify` call prevents that.
- `curl -s` POSTs to the `generateContent` endpoint with the API key in the `x-goog-api-key` header. `uiop:getenv` reads the key from the environment, and the `(or ... (error ...))` idiom fails at once with a clear message when the key is missing, instead of sending the header `x-goog-api-key: NIL`.
- The key does not appear in `curl`'s argument list. Command-line arguments are visible to every user on the machine (`ps` shows them) for as long as the process runs, so `-K -` tells `curl` to read extra options from standard input, and the `:input` stream supplies one line in curl's config-file syntax: `header = "x-goog-api-key: ..."`. `uiop:run-program` treats a string `:input` as a file name, which is why the code wraps the text in `make-string-input-stream`.
- `--max-time 60` limits the whole request to a minute; if Google never answers, `curl` exits with an error and `uiop:run-program` signals it, instead of hanging your REPL.
- A successful reply nests the text at `candidates[0].content.parts[0].text`. The final expression reaches it with `gethash` and `aref`.
- A failed request (bad key, unknown model, rate limit) returns JSON with an `error` object instead of `candidates`. The `unless` check turns that into a Lisp error that carries Google's own message, for example `Gemini: models/no-such-model is not found for API version v1beta...`.

## Running it

```bash
$ export GOOGLE_API_KEY=...   # from https://aistudio.google.com
$ sbcl --script gemini.lisp
```

Actual output (the wording varies between runs, as with any language model):

```text
"1 + 10 = 11"
```

Model names change: providers rename and retire models, and `gemini-3.5-flash-lite` was current when I wrote this. If you get a "model not found" error, list the models your key can use and pass one as the second argument:

```bash
$ curl -s -H "x-goog-api-key: $GOOGLE_API_KEY" \
    https://generativelanguage.googleapis.com/v1beta/models | grep '"name"'
```

## Using it

Pass a second argument to switch models: `(gemini "summarize this file" "gemini-3.5-flash")`. The function works well with later examples in the book: summarize the output of the web-scraping chapter, or answer questions about documents ranked by the BM25 chapter. Failures signal ordinary Lisp errors, so you can wrap calls in `handler-case` to retry after a rate limit or fall back to the local Ollama model in the next chapter.
