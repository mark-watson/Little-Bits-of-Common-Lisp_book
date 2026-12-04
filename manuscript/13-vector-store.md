# A tiny vector store

File: `vector-store.lisp`

Embedding-based semantic search in its simplest form: a hash table of labeled vectors and cosine-similarity ranking.

Cosine similarity measures the angle between two vectors, ignoring their magnitudes:

```$
\mathrm{cosine}(a, b) = \frac{a \cdot b}{\lVert a \rVert \, \lVert b \rVert}
```

## The code

```lisp
;; sbcl --script vector-store.lisp (in-memory dense vector store)

(defun v-dot (a b)
  (unless (= (length a) (length b))
    (error "Vector lengths differ: ~d vs ~d" (length a) (length b)))
  (loop for x across a for y across b sum (* x y)))

(defun v-norm (a)
  (sqrt (v-dot a a)))

(defun v-cosine (a b)
  (let ((na (v-norm a)) (nb (v-norm b)))
    (if (or (zerop na) (zerop nb)) 0.0 (/ (v-dot a b) (* na nb)))))

(defun make-vector-store ()
  (make-hash-table :test 'equal))

(defun store-add (store id text vec)
  (setf (gethash id store) (list text (coerce vec 'vector))))

(defun store-search (store query-vec &optional (k 3))
  (let ((qv (coerce query-vec 'vector)))
    (subseq
     (sort (loop for id being the hash-keys of store
                   using (hash-value item)
                 for score = (v-cosine qv (second item))
                 collect (list score id (first item)))
           #'> :key #'car)
     0 (min k (hash-table-count store)))))

;; Demo: Semantic vector search in 4D concept space
(let ((store (make-vector-store)))
  (store-add store "item-1" "queen"    #(0.90 0.90 0.05 0.10))
  (store-add store "item-2" "king"     #(0.95 0.10 0.05 0.10))
  (store-add store "item-3" "princess" #(0.80 0.95 0.05 0.15))
  (store-add store "item-4" "apple"    #(0.05 0.10 0.95 0.30))
  (store-add store "item-5" "banana"   #(0.05 0.10 0.90 0.95))

  (format t "Vector Store Entries: ~a~%" (hash-table-count store))

  (format t "~%Query 1: Royal female concept #(0.85 0.85 0.05 0.10)~%")
  (dolist (hit (store-search store #(0.85 0.85 0.05 0.10) 3))
    (format t "  [sim: ~5,3f] (~a) ~s~%"
            (first hit) (second hit) (third hit)))

  (format t "~%Query 2: Sweet fruit concept #(0.05 0.10 0.85 0.90)~%")
  (dolist (hit (store-search store #(0.05 0.10 0.85 0.90) 3))
    (format t "  [sim: ~5,3f] (~a) ~s~%"
            (first hit) (second hit) (third hit))))
```

## How it works

- `v-dot` steps through two vectors together with `loop ... across`, and `v-norm` reuses it for the Euclidean norm `\lVert a \rVert = \sqrt{a \cdot a}`$. A `loop` with two `across` clauses stops at the shorter vector without warning, so `v-dot` first checks that the lengths match. Mixing vectors from two embedding models is a common mistake, and an error beats a plausible but wrong score.
- `v-cosine` guards against division by zero: it defines a zero vector's similarity with anything as `0.0`.
- The store maps `id` to `(text vector)` in an `equal` hash table, so string IDs work. `store-add` coerces lists to vectors, so callers can pass either.
- `store-search` scores every entry, sorts in descending order, and returns the top `k`$ as `(score id text)` lists. `min` keeps `subseq` in bounds when the store holds fewer than `k`$ items.

## Running it

```bash
$ sbcl --script vector-store.lisp
```

Actual output:

```text
Vector Store Entries: 5

Query 1: Royal female concept #(0.85 0.85 0.05 0.10)
  [sim: 1.000] (item-1) "queen"
  [sim: 0.996] (item-3) "princess"
  [sim: 0.779] (item-2) "king"

Query 2: Sweet fruit concept #(0.05 0.10 0.85 0.90)
  [sim: 1.000] (item-5) "banana"
  [sim: 0.875] (item-4) "apple"
  [sim: 0.201] (item-3) "princess"
```

The demo uses hand-made 4D vectors whose axes roughly encode royalty, femininity, fruitiness, and sweetness. Query 1 (high royalty, female) ranks "queen" and "princess" above "king". Query 2 (a sweet fruit) ranks both fruits above the rest, and the sweetness axis puts the banana (0.95) well ahead of the apple (0.30).

## Using it

Replace the toy vectors with real embeddings from an API (Gemini and Ollama both offer embedding endpoints) and this code becomes a semantic search engine over your documents: split text into chunks, embed each chunk, `store-add` it, then `store-search` with the embedded question. Brute-force scoring handles thousands of vectors; beyond that, use an approximate-nearest-neighbor index. The interface here (add, search top-`k`$) matches what those indexes offer.
