# Web search with Exa and Brave

File: `search.lisp`

Two search APIs, one calling convention: `esearch` and `bsearch` each take a query string and return a list of `(title url text)` triples.

## The code

```lisp
;; sbcl --script search.lisp (Exa and Brave Search APIs)
#-quicklisp (load "~/quicklisp/setup.lisp")
(ql:quickload :com.inuoe.jzon :silent t)

(defun curl-json (secret-header &rest args)
  "Run curl with ARGS and parse the JSON reply. SECRET-HEADER goes to
curl on stdin (-K -), so API keys never appear in the process table."
  (let ((raw (uiop:run-program
              (list* "curl" "-s" "--max-time" "30" "-K" "-" args)
              :input (make-string-input-stream
                      (format nil "header = \"~a\"~%" secret-header))
              :output :string)))
    (handler-case (com.inuoe.jzon:parse raw)
      (error ()
        (error "Reply is not JSON: ~a"
               (subseq raw 0 (min 200 (length raw))))))))

(defun api-key (name)
  (or (uiop:getenv name) (error "~a is not set" name)))

(defun unescape (s)
  "Decode the few HTML entities that show up in search snippets."
  (when s
    (loop for (from . to) in '(("&#x27;" . "'") ("&#39;" . "'")
                               ("&quot;" . "\"") ("&lt;" . "<")
                               ("&gt;" . ">") ("&amp;" . "&"))
          do (loop for i = (search from s)
                     then (search from s :start2 (+ i (length to)))
                   while i
                   do (setf s (concatenate 'string (subseq s 0 i) to
                                           (subseq s (+ i (length from))))))
          finally (return s))))

(defun results (items text-key)
  "List of (title url text) for each hit."
  (map 'list
       (lambda (h)
         (list (unescape (gethash "title" h))
               (gethash "url" h)
               (unescape (gethash text-key h))))
       items))

(defun esearch (query &optional (n 5))
  (check-type n (integer 1 100))
  (results
   (gethash "results"
            (curl-json
             (format nil "x-api-key: ~a" (api-key "EXA_SEARCH_API_KEY"))
             "https://api.exa.ai/search"
             "-H" "Content-Type: application/json"
             "-d" (format nil
                   (concatenate
                    'string
                    "{\"query\":~a,\"numResults\":~d,"
                    "\"contents\":{\"text\":{\"maxCharacters\":300}}}")
                   (com.inuoe.jzon:stringify query) n)))
   "text"))

(defun bsearch (query &optional (n 5))
  (check-type n (integer 1 100))
  (results
   (gethash
    "results"
    (gethash
     "web"
     (curl-json
      (format nil "X-Subscription-Token: ~a"
              (api-key "BRAVE_SEARCH_API_KEY"))
      "-G" "https://api.search.brave.com/res/v1/web/search"
      "-H" "Accept: application/json"
      "--data-urlencode" (format nil "q=~a" query)
      "--data-urlencode" (format nil "count=~d" n)
      "--data-urlencode" "text_decorations=false")))
   "description"))

(print (esearch "Common Lisp SPARQL client" 3))
(print (bsearch "Sedona Arizona hiking" 3))
```

## How it works

- `curl-json` is a small, reusable helper: run `curl` with any arguments and parse the reply as JSON. `list*` puts `"curl" "-s" "--max-time" "30" "-K" "-"` in front of the caller's arguments. Its first parameter is the header that carries the API key; as in the Gemini chapter, `-K -` hands that header to `curl` on standard input, so the key never shows up in `ps`.
- When an API has a bad day it often answers with an HTML error page or a plain-text rate-limit message. `jzon:parse` would then signal a low-level parse error that says nothing about the cause, so `curl-json` catches it and signals `Reply is not JSON: ...` with the first 200 characters of the reply, which almost always names the real problem.
- `api-key` reads an environment variable and signals an error if it is unset, so a missing key fails at once instead of going out as the text `NIL`.
- `results` gives both APIs the same output shape. The two engines differ in one detail (Exa returns page content under the key `text`, Brave returns a snippet under `description`), so the text key is a parameter.
- `unescape` decodes the few HTML entities (`&#x27;`, `&quot;`, `&amp;`, ...) that search snippets contain. The inner `loop` restarts each `search` just past the text it inserted, so it never decodes a decoded `&` a second time.
- `esearch` POSTs JSON and asks Exa for up to 300 characters of page text per hit.
- `check-type` makes both functions reject a bad result count at once: `(esearch "q" "lots")` signals `The value of N is "lots", which is not of type (INTEGER 1 100)` instead of an obscure `format` error.
- `bsearch` uses `curl -G` with `--data-urlencode` to build a URL-encoded GET request, the right choice when parameters go in the query string rather than a JSON body. The `text_decorations=false` parameter tells Brave not to wrap matching words in `<strong>` tags.

## Running it

```bash
$ export EXA_SEARCH_API_KEY=...
$ export BRAVE_SEARCH_API_KEY=...
$ sbcl --script search.lisp
```

The program prints two lists, one per engine; each element is a `(title url text)` list. Actual output, with long README metadata lines in the Exa snippets cut:

```text
(("mark-watson/sparql" "https://github.com/mark-watson/sparql"
  "# Repository: mark-watson/sparql

Common Lisp SPARQL client code - see book \"Loving Common Lisp,
or the Savvy Programmer's Secret Weapon\"

- Primary language: Common Lisp ...")
 ("madnificent/cl-fuseki" "https://github.com/madnificent/cl-fuseki"
  "# madnificent/cl-fuseki

Common Lisp library for connecting to SPARQL endpoints.

- License: MIT License ...")
 ("mmontone/cl-sparql" "https://github.com/mmontone/cl-sparql"
  "# mmontone/cl-sparql

SPARQL query builder for Common Lisp

- License: MIT License ..."))

(("Hiking in Sedona, Arizona" "https://visitsedona.com/things-to-do/hiking/"
  "Sedona and the Verde Valley offer some of the most picturesque
hikes in the world. There are dozens of options to keep the novice
and experienced hiker delighted for many days–trails along rivers,
trails on mesas and high up in the mountains, ...")
 ("10 Best trails and hikes in Sedona | AllTrails"
  "https://www.alltrails.com/us/arizona/sedona"
  "Apart from the shuttle service, ... The Cathedral Rock hike is a
challenging yet beautiful trail in Sedona that offers great views of
the unique natural rock... ... An amazing natural wonder, Devil's
Bridge, is located near Sedona in Arizona's ...")
 ("The Best Hikes in Sedona, Arizona | A Hiking Travel Guide"
  "https://zannavandijk.co.uk/the-best-hikes-in-sedona/"
  "This is a relatively easy hike with non-stop views of iconic Sedona
rock formations. The trail starts as a loop around the butte and then
you have the option of adding on the climb up Bell Rock which I highly
recommend, the views are incredible!"))
```

Search results change over time, so your hits will differ. `Devil's Bridge` prints with a real apostrophe: Brave sent `Devil&#x27;s`, and `unescape` decoded it.

## Using it

Use these two functions for retrieval-augmented generation: search, then put the `(title url text)` triples into a prompt for the Gemini or Ollama chapters. Exa is a neural search engine and often finds related pages that share no keywords with the query; Brave is a classic keyword index with its own crawl of the web. Running both and merging the results is a cheap way to improve recall.
