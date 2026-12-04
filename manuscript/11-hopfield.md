# Associative memory with Hopfield networks

File: `hopfield.lisp`

A Hopfield network stores patterns as attractors (stable states) of a dynamical system: train it with Hebbian learning, then present a corrupted pattern and let the network settle into the nearest stored pattern.

Training on bipolar patterns `x^{(p)} \in \{-1, +1\}^N`$ sets the weights to the outer-product sum:

```$
w_{ij} = \sum_{p} x_i^{(p)} x_j^{(p)} \quad (i \neq j), \qquad w_{ii} = 0
```

Recalling iterates the sign rule `s_i \leftarrow \mathrm{sgn}\!\left(\sum_j w_{ij} s_j\right)`$, which never increases the energy:

```$
E(s) = -\frac{1}{2} \sum_{i=1}^{N} \sum_{j=1}^{N} w_{ij}\, s_i\, s_j
```

when neurons update one at a time, so the energy falls until the state reaches a stored pattern.

## The code

```lisp
;; sbcl --script hopfield.lisp (Hopfield associative neural network)

(defun hopfield-train (patterns size)
  (let ((w (make-array (list size size) :initial-element 0)))
    (dolist (p patterns w)
      (dotimes (i size)
        (dotimes (j size)
          (unless (= i j)
            (incf (aref w i j) (* (nth i p) (nth j p)))))))))

(defun hopfield-recall (w input &optional (max-sweeps 10))
  "Update neurons one at a time, in place, until a full sweep changes
nothing. Returns the final state and the number of sweeps used."
  (let ((state (copy-seq input))
        (n (length input)))
    (dotimes (sweep max-sweeps (values state max-sweeps))
      (let ((changed nil))
        (dotimes (i n)
          (let* ((sum (loop for j below n
                            sum (* (aref w i j) (nth j state))))
                 (new (if (>= sum 0) 1 -1)))
            (unless (= new (nth i state))
              (setf (nth i state) new
                    changed t))))
        (unless changed
          (return (values state (1+ sweep))))))))

(defun hopfield-energy (w state)
  (- (* 0.5
        (loop for i below (length state)
              sum (loop for j below (length state)
                        sum (* (aref w i j)
                               (nth i state)
                               (nth j state)))))))

(defun show-pattern (pat &optional (width 4))
  (loop for i from 0 below (length pat)
        do (format t "~a " (if (= (nth i pat) 1) "#" "."))
        when (zerop (mod (1+ i) width)) do (terpri)))

;; Demo: Train on 16-bit 'X' and 'O' patterns, recall corrupted pattern
(let* ((pattern-x '( 1 -1 -1  1
                    -1  1  1 -1
                    -1  1  1 -1
                     1 -1 -1  1))
       (pattern-o '( 1  1  1  1
                     1 -1 -1  1
                     1 -1 -1  1
                     1  1  1  1))
       (w (hopfield-train (list pattern-x pattern-o) 16))
       ;; Corrupt pattern-x by flipping 3 bits (indices 0, 5, 10)
       (noisy (let ((cp (copy-seq pattern-x)))
                (dolist (idx '(0 5 10) cp)
                  (setf (nth idx cp) (- (nth idx cp)))))))
  (format t "Original Pattern 'X' (Energy: ~,1f):~%"
          (hopfield-energy w pattern-x))
  (show-pattern pattern-x)
  (format t "~%Noisy Pattern with 3 bit-flips (Energy: ~,1f):~%"
          (hopfield-energy w noisy))
  (show-pattern noisy)
  (multiple-value-bind (recalled sweeps) (hopfield-recall w noisy)
    (format t "~%Recalled Associative Memory (Energy: ~,1f):~%"
            (hopfield-energy w recalled))
    (show-pattern recalled)
    (format t "~%Recovered perfectly? ~a (stable after ~d sweeps)~%"
            (equal recalled pattern-x) sweeps)))
```

## How it works

- `hopfield-train` adds the outer product of each pattern into an `N \times N`$ weight matrix and skips the diagonal, so the whole learning rule is one `incf`.
- `hopfield-recall` copies the input (so it does not change the caller's list) and sweeps over the neurons, updating each one *in place*, so later neurons in the same sweep see their neighbors' new values. These *asynchronous* updates guarantee that the energy never rises. (Synchronous updates, where every neuron reads the previous sweep's state, can flip between two states forever.) `(if (>= sum 0) 1 -1)` is the sign activation.
- Recall stops when a full sweep changes nothing, meaning the state has reached a fixed point, and returns the number of sweeps as a second value. `max-sweeps` is only a safety limit.
- `hopfield-energy` computes the Lyapunov function above; the demo uses it to show recall making progress.
- `show-pattern` renders a bipolar list as a `#`/`.` grid.

## Running it

```bash
$ sbcl --script hopfield.lisp
```

Actual output:

```text
Original Pattern 'X' (Energy: -144.0):
# . . #
. # # .
. # # .
# . . #

Noisy Pattern with 3 bit-flips (Energy: -52.0):
. . . #
. . # .
. # . .
# . . #

Recalled Associative Memory (Energy: -144.0):
# . . #
. # # .
. # # .
# . . #

Recovered perfectly? T (stable after 2 sweeps)
```

The corrupted pattern starts at energy `-52.0`. The first sweep fixes all three flipped bits and returns the network to the stored `X` at energy `-144.0`; the second sweep changes nothing, which tells `hopfield-recall` to stop.

## Using it

Hopfield networks make good teaching tools for attractor dynamics, Hebbian learning, and energy minimization, all in about sixty lines. Their capacity is small (roughly `0.15N`$ random patterns before patterns interfere), but the same outer-product idea appears again in modern work on associative memory and attention. Try training on the `O` pattern, corrupting *it*, and checking that recall lands on `O`; then store more patterns than the capacity allows and watch the network produce spurious mixtures.
