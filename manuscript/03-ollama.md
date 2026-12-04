# Local LLMs with Ollama

File: `ollama.lisp`

This chapter uses the same pattern as the Gemini chapter, but calls a model on your own machine through Ollama's HTTP API.

## The code

```lisp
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
```

## How it works

- Ollama serves a local HTTP API on port 11434. The `/api/generate` endpoint takes a model name and a prompt.
- `"stream":false` asks for the whole reply in one JSON document instead of a stream of token fragments, so a single `jzon:parse` handles it.
- `"think":false` turns off the reasoning trace on models that have one (like the Qwen 3 family), so the `response` field holds just the answer.
- The reply's `response` key holds the generated text, which the function returns. When something fails (most often a model you have not pulled), the reply has an `error` key instead, and the final `or` signals it as a Lisp error such as `Ollama: model 'llama9' not found`. A reply with neither key still produces a readable message, `Ollama: no response in reply`, rather than `Ollama: NIL`. If the server is down, `curl` exits with a non-zero status and `uiop:run-program` signals an error itself.
- `--max-time 300` is generous on purpose: the first call after starting the server loads the model into memory, which can take a while on a laptop. The limit still guarantees the call returns eventually.

## Running it

Install Ollama, pull the model (`ollama pull qwen3.5:4b`), start the server, then:

```bash
$ sbcl --script ollama.lisp
```

Actual output (the wording varies between runs):

```text
"The result of $1 + 10$ is **11**."
```

Model tags change over time too. `ollama list` shows the models you have pulled, and <https://ollama.com/library> lists the ones you can pull; pass any of them as the second argument.

## Using it

Local models are private, cost nothing per call, and work offline, which suits batch jobs over local documents (pair this with the summarizer or vector-store chapters). Change the model name to use any model you have pulled: `(ollama "hi" "llama3.2")`. Speed depends on your hardware; small 4B models run well on a laptop.
