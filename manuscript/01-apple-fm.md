{mainmatter}

# On-device AI with Apple foundation models

File: `apple-system-model.lisp`

Recent macOS versions ship with Apple's on-device foundation model, which scripts reach through the `fm` command-line tool. This ten-line program is the shortest LLM client in the book: no API key, no network, no bill.

## The code

```lisp
;; sbcl --script apple-system-model.lisp (macOS Apple Foundation Model)
(require :uiop)

(defun apple-fm (prompt)
  (string-trim '(#\Space #\Newline #\Return)
               (uiop:run-program
                (list "fm" "respond" "--no-stream" prompt)
                :output :string)))

(print (apple-fm "what is 1 + 10?"))
```

## How it works

- `(require :uiop)` loads UIOP, the portability library that ships with SBCL. `sbcl --script` skips your init files, so a script must load UIOP itself before it can call `uiop:run-program`, which this book uses throughout to run external commands and capture their output. (The Quicklisp-based examples get UIOP for free, because loading Quicklisp loads ASDF, which includes it.)
- `apple-fm` runs `fm respond --no-stream <prompt>` and captures standard output as a string with `:output :string`. The `--no-stream` flag makes `fm` print the whole reply at once instead of streaming tokens.
- `string-trim` removes the whitespace that `fm` adds around the reply.

## Running it

You need macOS with Apple Intelligence turned on and the `fm` license accepted (`sudo fm license`). Then:

```bash
$ sbcl --script apple-system-model.lisp
```

The program prints the model's reply as a Lisp string. Actual output (the wording varies between runs):

```text
"11"
```

## Using it

The model runs on your Mac, so use it for prompts that should not leave the machine: summarizing private notes, classifying local documents, or adding small language tasks to Lisp scripts. The trade-offs: the model is small and weaker than hosted models, and this interface gives no control over temperature or system prompts. For harder tasks, see the Gemini and Ollama chapters that follow.
