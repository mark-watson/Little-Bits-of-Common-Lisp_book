# Extractive text summarization

File: `summarizer.lisp`

A classic method from before neural networks: score each sentence by the average frequency of its significant words, keep the top few, and print them in their original order.

```$
\mathrm{score}(s) = \frac{1}{|s|} \sum_{w \in s} \mathrm{freq}(w)
```

where `\mathrm{freq}(w)`$ counts occurrences of word `w`$ across the whole document. Words on a short stop-word list get a frequency of zero, but they still count toward the sentence length `|s|`$, so filler words lower a sentence's score.

## The code

```lisp
;; sbcl --script summarizer.lisp (extractive text summarization)

(defparameter *stop-words*
  '("the" "a" "an" "in" "on" "at" "to" "for" "of" "and" "or" "is"
    "are" "was" "were" "it" "that" "this" "with" "as" "by" "from"
    "be" "has" "have" "its"))

(defun words (text)
  (loop with len = (length text) and acc = nil and res = nil
        for i from 0 below len
        for ch = (char text i)
        do (if (alphanumericp ch)
               (push (char-downcase ch) acc)
               (when acc
                 (push (coerce (nreverse acc) 'string) res)
                 (setf acc nil)))
        finally (when acc (push (coerce (nreverse acc) 'string) res))
                (return (nreverse res))))

(defun split-sentences (text)
  "Sentences end at . ! or ? followed by whitespace or the end of TEXT,
so 3.14 and v1.2 do not split."
  (loop with len = (length text) and start = 0 and res = nil
        for i from 0 below len
        for ch = (char text i)
        when (and (member ch '(#\. #\! #\?))
                  (or (= (1+ i) len)
                      (member (char text (1+ i))
                              '(#\Space #\Tab #\Newline #\Return))))
          do (let ((s (string-trim '(#\Space #\Tab #\Newline #\Return)
                                   (subseq text start (1+ i)))))
               (when (> (length s) 0) (push s res))
               (setf start (1+ i)))
        finally (let ((s (string-trim
                          '(#\Space #\Tab #\Newline #\Return)
                          (subseq text start len))))
                  (when (> (length s) 0) (push s res)))
                (return (nreverse res))))

(defun summarize (text &optional (n 2))
  (let* ((sentences (split-sentences text))
         (word-lists (mapcar #'words sentences)) ; tokenize once
         (freqs (make-hash-table :test 'equal)))
    (dolist (ws word-lists)
      (dolist (w ws)
        (unless (member w *stop-words* :test #'string=)
          (incf (gethash w freqs 0)))))
    (let ((scored
            (loop for s in sentences for idx from 0
                  for ws in word-lists
                  for score = (if (null ws) 0.0
                                  (/ (loop for w in ws
                                           sum (gethash w freqs 0))
                                     (float (length ws))))
                  collect (list score idx s))))
      (mapcar #'third
              (sort (subseq (stable-sort scored #'> :key #'first)
                            0 (min n (length scored)))
                    #'< :key #'second)))))

;; Demo: Multi-sentence paragraph extraction
(let* ((text
        (concatenate
         'string
         "Common Lisp is an expressive, multi-paradigm programming "
         "language with a rich history in artificial intelligence. "
         "It features dynamic typing, an advanced object system, "
         "and syntactic macros that allow programmers to create "
         "domain-specific languages. "
         "Extractive summarization algorithms score sentences based "
         "on significant word frequencies across a document. "
         "In this example, we calculate term frequencies and rank "
         "sentences to produce a concise summary. "
         "Common Lisp continues to empower developers to build "
         "complex symbolic and numerical systems with high "
         "productivity."))
       (summary (summarize text 2)))
  (format t "Original text: ~a sentences.~%~%"
          (length (split-sentences text)))
  (format t "Extractive 2-Sentence Summary:~%")
  (dolist (s summary)
    (format t "  • ~a~%" s)))
```

## How it works

- `words` and `split-sentences` use the same hand-written scanner pattern as the BM25 chapter: `loop` over characters, collect them, and emit at boundaries. Sentences end at `.`, `!`, or `?` followed by whitespace or the end of the text, so numbers like `3.14` and version strings like `v1.2` stay inside their sentence. (`words` copies BM25's `tokenize`; six duplicated lines keep every file in this book self-contained.)
- An `equal` hash table counts word frequencies and skips `*stop-words*`, so common function words do not dominate the scores. `summarize` tokenizes each sentence once into `word-lists` and uses those lists for both the counting pass and the scoring pass.
- A sentence's score is the *average* of its word frequencies; dividing by sentence length stops long sentences from winning just by having more words.
- The last expression needs care: sort by score in descending order, take the top `n` with `subseq`, then `sort` *again* by sentence index in ascending order. The second sort restores document order so the summary reads naturally. The first sort is a `stable-sort`: plain `sort` may reorder equal elements arbitrarily, so with ties at the cutoff the chosen sentences could differ between Lisp implementations. `stable-sort` keeps tied sentences in document order, so earlier sentences win ties.
- `summarize` never changes its input; the `(score idx s)` lists carry each sentence's index through both sorts.

## Running it

```bash
$ sbcl --script summarizer.lisp
```

Actual output:

```text
Original text: 5 sentences.

Extractive 2-Sentence Summary:
  • Extractive summarization algorithms score sentences based on significant word frequencies across a document.
  • Common Lisp continues to empower developers to build complex symbolic and numerical systems with high productivity.
```

## Using it

Pass it the output of the web-scraping chapter: `(summarize (page-text url) 3)` summarizes the web page at `url` without any AI service (load `webscraping.lisp` too, or load every chapter with `load.lisp` from the last chapter). It also works as a first pass before an LLM: pick the top sentences locally, then ask Gemini or Ollama to rewrite just those. Adjust `*stop-words*` for your domain, and treat the sentence splitter as a heuristic (abbreviations like "Dr." fool it).
