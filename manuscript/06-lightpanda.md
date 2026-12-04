# JavaScript-rendered pages with Lightpanda

File: `lightpanda.lisp`

Some pages show little content until JavaScript runs. Lightpanda is a small headless browser built for this case; here Lisp runs it as a subprocess.

## The code

```lisp
;; sbcl --script lightpanda.lisp   (needs the lightpanda binary on PATH)
(require :uiop)

(defun lightpanda (url &optional (dump "html"))
  "DUMP is a text format: html, markdown, semantic_tree,
semantic_tree_text, or structured_data."
  (uiop:run-program
   (list "lightpanda" "fetch" "--dump" dump
         "--log-level" "warn" url)
   :output :string))

(defun decode-amp (s)
  "Replace each &amp; in S with &."
  (loop for i = (search "&amp;" s) then (search "&amp;" s :start2 (1+ i))
        while i
        do (setf s (concatenate 'string (subseq s 0 (1+ i))
                                (subseq s (+ i 5))))
        finally (return s)))

(defun links (html)
  "Values of href=\"...\" and href='...' attributes, &amp; decoded.
A string scan, not an HTML parser: unquoted href values are skipped."
  (loop for i = (search "href=" html)
          then (search "href=" html :start2 (+ i 5))
        for q = (and i (< (+ i 5) (length html)) (char html (+ i 5)))
        for end = (and (member q '(#\" #\'))
                       (position q html :start (+ i 6)))
        while i
        when end collect (decode-amp (subseq html (+ i 6) end))))

(print (lightpanda "https://markwatson.com/" "markdown"))
(print (links (lightpanda "https://markwatson.com/")))
```

## How it works

- `lightpanda fetch` renders the page (JavaScript included) and dumps it as text: raw `html`, a `markdown` conversion, the `semantic_tree` variants that expose the page's structure, or `structured_data` (JSON-LD, OpenGraph, and meta tags as JSON). Lightpanda can also dump `pdf` and `png`, but those are binary and this function returns a string, so it sticks to the text formats. `--log-level warn` keeps diagnostics off standard output so the return value stays clean.
- `links` is a simple string scan, not an HTML parser: `search` finds each `href=` marker, the next character must be a double or single quote (HTML allows both), and `position` finds the matching closing quote. Unquoted `href` values are skipped. URLs inside HTML attributes write `&` as the entity `&amp;` (`/page?a=1&amp;b=2`), so `decode-amp` turns each one back into `&`, restarting its `search` just past the inserted character so it never decodes the same text twice. That covers the tidy HTML a renderer emits; for arbitrary HTML, use the parser in the web-scraping chapter.

## Running it

Install Lightpanda so the `lightpanda` binary is on your `PATH`, then:

```bash
$ sbcl --script lightpanda.lisp
```

The first `print` shows the home page as a Markdown string (headings, links, and text without HTML markup). Actual output, abridged:

```text
"[Mark Watson ](https://markwatson.com/#)
- [Systems Thinking](https://markwatson.com/#systems)
- [Books](https://markwatson.com/#books)
- [Connect](https://markwatson.com/#connect)
- [Free Mentoring](https://markwatson.com/#mentoring)
- [Flagstaff Arizona](https://markwatson.com/flagstaff.html)
- [Blogspot](https://mark-watson.blogspot.com/)
- [Substack](https://marklwatson.substack.com/)
- [GitHub](https://github.com/mark-watson)
- [Leanpub](https://leanpub.com/u/markwatson)

# Mark Watson

****Systems Thinker & Generalist AI Expert****

Synthesizing complex technologies across 40\\+ years of computing.
I approach artificial intelligence through a systems\\-thinking lens
by bridging modern LLMs, neural networks, knowledge graphs, and
symbolic reasoning with large\\-scale distributed architectures.

Self\\-funded open source researcher and author, with engineering
and advisory experience for organizations including **Google**,
**Mind AI**, **Capital One**, **Disney**, **SAIC/Leidos**, **DARPA**,
**Babylist**, **Olive AI**, and **CompassLabs**.
...
"
```

The second prints a list of the page's href strings. Actual output, abridged:

```text
("/index.css" "#" "#systems" "#books" "#connect" "#mentoring"
 "/flagstaff.html" "https://mark-watson.blogspot.com/"
 "https://marklwatson.substack.com" "https://github.com/mark-watson"
 "https://leanpub.com/u/markwatson" "#systems" "#books" "#connect"
 "https://leanpub.com/pythonai/read" "https://leanpub.com/pythonai"
 "https://leanpub.com/lovinglisp/read" "https://leanpub.com/lovinglisp"
 "https://leanpub.com/clojureai/read" "https://leanpub.com/clojureai"
 "https://leanpub.com/haskell-cookbook/read"
 "https://leanpub.com/haskell-cookbook/" "https://leanpub.com/javaai/read"
 "https://leanpub.com/javaai" "https://leanpub.com/hy-lisp-python/read"
 "https://leanpub.com/hy-lisp-python"
 ...
 "https://leanpub.com/u/markwatson" "/flagstaff.html" "/privacy.html")
```

## Using it

The `markdown` dump suits AI pipelines: it turns a JavaScript-heavy page into compact text you can pass to a model from the Gemini or Ollama chapters. For interactive work (clicking links, filling in forms, waiting for content), run `lightpanda serve`, which exposes the Chrome DevTools Protocol over a WebSocket, and control it from a CDP client. This chapter covers the simple case: one subprocess call per page.
