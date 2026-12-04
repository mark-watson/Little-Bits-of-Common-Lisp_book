# Web scraping with Plump

File: `webscraping.lisp`

When a page is plain HTML, you do not need a browser: fetch it with `curl`, parse it into a DOM with Plump, and walk the tree.

## The code

```lisp
;; sbcl --script webscraping.lisp   (needs Quicklisp + curl)
#-quicklisp (load "~/quicklisp/setup.lisp")
(ql:quickload '(:plump :clss :cl-ppcre) :silent t)

(defun fetch (url)
  (plump:parse
   (uiop:run-program
    (list "curl" "-fsL" "--max-time" "30" "-A" "Mozilla/5.0" url)
    :output :string)))

(defun text (node)
  "Text of NODE, skipping boilerplate; block tags become newlines."
  (let ((tag (and (plump:element-p node)
                  (string-downcase (plump:tag-name node)))))
    (cond ((plump:text-node-p node)
           (cl-ppcre:regex-replace-all "\\s+" (plump:text node) " "))
          ((member tag
                   '("script" "style" "head" "nav" "header"
                     "footer" "noscript" "iframe")
                   :test #'equal)
           "")
          ((plump:nesting-node-p node)
           (let ((s (format nil "~{~a~}"
                            (map 'list #'text (plump:children node)))))
             (if (member tag '("p" "div" "li" "br" "tr" "h1" "h2"
                               "h3" "h4" "h5" "h6" "section"
                               "article" "ul" "ol" "pre" "blockquote")
                          :test #'equal)
                 (format nil "~%~a~%" s)
                 s)))
          (t ""))))

(defun clean (s)
  (string-trim
   '(#\Space #\Newline)
   (cl-ppcre:regex-replace-all
    "\\n{3,}"
    (cl-ppcre:regex-replace-all "(?m)^ +| +$" s "")
    (format nil "~%~%"))))

(defun dom (page)
  "PAGE is either a URL string or an already-parsed plump DOM."
  (if (stringp page) (fetch page) page))

(defun headers (page)
  (map 'list (lambda (h) (clean (text h)))
       (clss:select "h1,h2,h3,h4,h5,h6" (dom page))))

(defun page-text (page) (clean (text (dom page))))

(let ((root (fetch "https://markwatson.com")))
  (print (headers root))
  (format t "~%~%~a~%" (page-text root)))
```

## How it works

- Three libraries do most of the work: `plump` parses HTML into a DOM, `clss` adds CSS-selector queries over that DOM, and `cl-ppcre` provides regular expressions for whitespace cleanup.
- `fetch` runs `curl -fsL` with a browser-like `User-Agent` and parses the reply. `-L` follows redirects, and `-f` makes curl exit with an error on an HTTP 404 or 500 instead of returning the server's error page as content; `uiop:run-program` then signals a `subprocess-error`. `--max-time 30` gives up on a server that never finishes sending the page.
- `text` does the main work: a recursive DOM walk that skips boilerplate elements (`script`, `style`, `nav`, `header`, `footer`, ...), collapses whitespace inside text nodes, and turns block-level tags into newlines so the output keeps the page's paragraph structure.
- `clean` tidies the result: it strips spaces at the start and end of each line, collapses runs of three or more newlines into one blank line, and trims the ends.
- `headers` uses `clss`: one CSS selector finds all `h1` through `h6` elements.
- `dom` lets `headers` and `page-text` accept either a URL or a parsed DOM. The demo uses this to download the page once and run both functions on the same tree.

## Running it

```bash
$ sbcl --script webscraping.lisp
```

Actual output (showing the full `headers` list and the opening paragraphs of `page-text`):

```text
("Mark Watson" "Systems Thinking & Generalist AI"
 "Read My Books — Many for Free" "Connect & Interests"
 "Free Mentoring for Technical Projects" "Holistic Systems Architecture"
 "Neuro-Symbolic Integration" "Multi-Paradigm Polyglot"
 "40+ Years of Long-Horizon Vision" "Loving Lisp Is Being Rewritten"
 "Writings & Blogs" "Open Source" "Consulting" "Interests & Music"
 "How It Works" "Additional eBooks on Leanpub"
 "Traditional Publications (Springer-Verlag, McGraw-Hill, Morgan Kaufmann)"
 "Free Semantic Web PDFs & Material")

Mark Watson

Systems Thinker & Generalist AI Expert

Synthesizing complex technologies across 40+ years of computing. I
approach artificial intelligence through a systems-thinking lens by
bridging modern LLMs, neural networks, knowledge graphs, and symbolic
reasoning with large-scale distributed architectures.

Self-funded open source researcher and author, with engineering and
advisory experience for organizations including Google, Mind AI,
Capital One, Disney, SAIC/Leidos, DARPA, Babylist, Olive AI, and
CompassLabs.

40+ Years in AI

20+ Books Published

55 US Patents
...
```

## Using it

`page-text` pairs well with the summarizer chapter: summarize any web page with `(summarize (page-text url) 3)`. That one-liner needs definitions from two files, so load both (`(load "webscraping.lisp")` runs its demo too, which is harmless) or load every chapter at once with `load.lisp`, described in the last chapter. `headers` alone is handy for skimming a page's structure. Compared with the Lightpanda chapter, this approach is faster and needs no external binary, but it never runs JavaScript.
