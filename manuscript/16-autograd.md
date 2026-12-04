# Scalar automatic differentiation

File: `autograd.lisp`

The core algorithm of every neural-network library, in about eighty lines: build a computation graph of scalar operations, then traverse it in reverse, accumulating gradients with the chain rule.

Each node records its value, its parents, and a closure that computes the *local* gradient of its operation. Reverse-mode differentiation sets the output's gradient to `1`$ and propagates backward: for `c = a \cdot b`$ the local rules are `\partial c / \partial a = b`$ and `\partial c / \partial b = a`$; for addition both partials are `1`$; for `\mathrm{relu}`$ the gradient passes only where the output is positive.

## The code

```lisp
;; sbcl --script autograd.lisp   (scalar automatic differentiation DAG)

(defstruct (val (:constructor %val (data &optional prev op backward)))
  data (grad 0.0) prev op backward)

(defun val (d) (if (val-p d) d (%val (float d 1.0))))

(defun v+ (a b)
  (let* ((a (val a))
         (b (val b))
         (out (%val (+ (val-data a) (val-data b)) (list a b) '+)))
    (setf (val-backward out)
          (lambda ()
            (incf (val-grad a) (val-grad out))
            (incf (val-grad b) (val-grad out))))
    out))

(defun v* (a b)
  (let* ((a (val a))
         (b (val b))
         (out (%val (* (val-data a) (val-data b)) (list a b) '*)))
    (setf (val-backward out)
          (lambda ()
            (incf (val-grad a) (* (val-data b) (val-grad out)))
            (incf (val-grad b) (* (val-data a) (val-grad out)))))
    out))

(defun v-relu (a)
  (let* ((a (val a))
         (out (%val (max 0.0 (val-data a)) (list a) 'relu)))
    (setf (val-backward out)
          (lambda ()
            (incf (val-grad a)
                  (if (> (val-data out) 0.0) (val-grad out) 0.0))))
    out))

(defun topo-sort (root)
  "Every node reachable from ROOT, ROOT first, each node before its
parents (reverse topological order)."
  (let ((topo nil) (visited (make-hash-table :test 'eq)))
    (labels ((build (v)
               (unless (gethash v visited)
                 (setf (gethash v visited) t)
                 (dolist (p (val-prev v)) (build p))
                 (push v topo))))
      (build root))
    topo))

(defun zero-grad (root)
  (dolist (v (topo-sort root)) (setf (val-grad v) 0.0)))

(defun backward (root)
  (let ((topo (topo-sort root)))
    (setf (val-grad root) 1.0)
    (dolist (v topo)
      (when (val-backward v) (funcall (val-backward v))))))

;; Demo: d = (a * b) + c,  e = relu(d)
(let* ((a (val 2.0))
       (b (val -3.0))
       (c (val 10.0))
       (d (v+ (v* a b) c))
       (e (v-relu d)))
  (backward e)
  (format t "Forward:  d = (a * b) + c = (~a * ~a) + ~a = ~a~%"
          (val-data a) (val-data b) (val-data c) (val-data d))
  (format t "          e = relu(d) = ~a~%" (val-data e))
  (format t "Gradients after (backward e):~%")
  (format t "  de/de = ~4,2f~%" (val-grad e))
  (format t "  de/dd = ~4,2f~%" (val-grad d))
  (format t "  de/dc = ~4,2f  (expected 1.0)~%" (val-grad c))
  (format t "  de/da = ~4,2f  (expected b = -3.0)~%" (val-grad a))
  (format t "  de/db = ~4,2f  (expected a = 2.0)~%" (val-grad b))
  (backward e)                          ; stale gradients compound...
  (format t "Second (backward e), no reset: de/da = ~4,2f  (wrong)~%"
          (val-grad a))
  (zero-grad e)                         ; ...so reset between passes
  (backward e)
  (format t "After (zero-grad e) (backward e): de/da = ~4,2f~%"
          (val-grad a)))
```

## How it works

- `defstruct` with a renamed internal constructor `%val` is a common Lisp pattern: the public function `val` then acts as a smart constructor that coerces numbers to floats and returns existing nodes unchanged. That lets `v+` accept `(v+ 2 x)` as easily as `(v+ x y)`.
- Each operation builds its output node, then installs a `backward` closure that captures the inputs. The closure *adds* (`incf`) to parent gradients rather than assigning them, which correctness requires when a value appears in the graph more than once: `(v* x x)` must give `x` a gradient of `2x`, one term from each use.
- `topo-sort` orders the graph with a depth-first search (`labels` defines the local recursive `build`; an `eq` hash table tracks visited nodes). Each node is pushed after its parents, so the finished list starts at the root and lists every node before its parents: reverse topological order.
- `backward` sets the root's gradient to `1.0` and runs the closures in that order (root first), so each node's gradient is final before its own closure runs.
- `zero-grad` reuses `topo-sort` to set every gradient in the graph back to `0.0`. Because the closures *add* to gradients, a second `backward` on the same graph without a reset gives wrong answers; the demo shows it.
- `op` exists only for inspection and debugging; the closures do all the computation.

## Running it

```bash
$ sbcl --script autograd.lisp
```

Actual output:

```text
Forward:  d = (a * b) + c = (2.0 * -3.0) + 10.0 = 4.0
          e = relu(d) = 4.0
Gradients after (backward e):
  de/de = 1.00
  de/dd = 1.00
  de/dc = 1.00  (expected 1.0)
  de/da = -3.00  (expected b = -3.0)
  de/db = 2.00  (expected a = 2.0)
Second (backward e), no reset: de/da = -12.00  (wrong)
After (zero-grad e) (backward e): de/da = -3.00
```

By hand, the forward pass is:

```$
\begin{aligned}
d &= a \cdot b + c = (2)(-3) + 10 = 4 \\
e &= \mathrm{relu}(d) = \max(0, 4) = 4
\end{aligned}
```

and since `e = d`$ here (the relu is in its linear region), the chain rule gives:

```$
\begin{aligned}
\frac{\partial e}{\partial d} &= 1, &
\frac{\partial e}{\partial c} &= 1 \\
\frac{\partial e}{\partial a} &= b = -3, &
\frac{\partial e}{\partial b} &= a = 2
\end{aligned}
```

This matches the program's output exactly.

The last two lines show why `zero-grad` exists. The second `backward` resets only the root's gradient; every other node still holds the gradient from the first pass, and the closures add to it. The error is worse than doubling, because stale values compound as they flow down the graph: `d` goes from 1 to 2, the product node `a * b` receives 2 on top of its old 1 to reach 3, and `a` gains `b \cdot 3 = -9`$ on top of its old `-3`$, ending at `-12`$. After `zero-grad`, the same `backward` gives the correct `-3`$ again.

## Using it

This is Andrej Karpathy's *micrograd* idea, ported to Lisp. To turn it into a trainable neuron: add `v-tanh` or `v-exp` (each needs only its local gradient), build a dot product from `v*` and `v+`, and write a training loop that calls `zero-grad` and then `backward` on a loss node each step, and moves each leaf value by `-lr * grad`.
