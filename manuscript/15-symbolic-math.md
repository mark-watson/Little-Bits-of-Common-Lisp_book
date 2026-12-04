# Symbolic polynomial math

File: `symbolic-math.lisp`

A small computer-algebra system: polynomials as association lists, exact rational arithmetic (addition, subtraction, multiplication), derivatives, integrals, and definite integrals by the fundamental theorem of calculus.

The program stores a polynomial as a sorted alist of `(exponent . coefficient)` pairs with like terms combined and zeros dropped, so `3x^2 - x + 5`$ is `((2 . 3) (1 . -1) (0 . 5))`. The calculus is the power rule in both directions:

```$
\frac{d}{dx} x^n = n\, x^{n-1}, \qquad \int x^n\, dx = \frac{x^{n+1}}{n+1}
```

and a definite integral evaluates the antiderivative at the endpoints:

```$
\int_a^b p(x)\, dx = F(b) - F(a)
```

## The code

```lisp
;; sbcl --script symbolic-math.lisp   (symbolic polynomial calculus)
;;;; Polynomials are alists ((exponent . coefficient) ...):
;;;; descending exponents, like terms combined, zeros dropped.
;;;; 3x^2 - x + 5 = ((2 . 3) (1 . -1) (0 . 5))

(defun normalize (terms)
  (let ((h (make-hash-table)))
    (loop for (e . c) in terms do (incf (gethash e h 0) c))
    (sort (loop for e being the hash-keys of h using (hash-value c)
                unless (zerop c) collect (cons e c))
          #'> :key #'car)))

(defun poly (&rest coefs)               ; (poly 3 -1 5) => 3x^2 - x + 5
  (normalize
   (loop for c in (reverse coefs) for e from 0 collect (cons e c))))

;;; Arithmetic & evaluation
(defun p+ (&rest ps) (normalize (apply #'append ps)))
(defun scale (p k)
  (normalize (loop for (e . c) in p collect (cons e (* k c)))))
(defun p- (p q)      (p+ p (scale q -1)))
(defun p* (p q)                         ; every term times every term
  (normalize (loop for (e1 . c1) in p
                   append (loop for (e2 . c2) in q
                                collect (cons (+ e1 e2) (* c1 c2))))))
(defun degree (p)    (if p (caar p) -1))
(defun evaluate (p x) (loop for (e . c) in p sum (* c (expt x e))))

;;; Calculus: power rule, reverse power rule, fundamental theorem
(defun deriv (p &optional (n 1))
  (if (zerop n) p
      (deriv
       (loop for (e . c) in p
             unless (zerop e)
             collect (cons (1- e) (* e c)))
       (1- n))))

(defun integ (p &optional (n 1))
  (if (zerop n) p
      (integ
       (loop for (e . c) in p
             collect (cons (1+ e) (/ c (1+ e))))
       (1- n))))

(defun bound (b)                        ; rationals stay exact
  (case b
    (:pi (float pi 1d0))
    (:e (exp 1d0))
    (t (if (rationalp b) b (float b 1d0)))))

(defun definite (p a b)
  (let ((f (integ p)))
    (- (evaluate f (bound b)) (evaluate f (bound a)))))

(defun critical-point-p (p x &optional (tol 1d-9))
  (< (abs (evaluate (deriv p) x)) tol))

;;; Display
(defun term->string (e c v)             ; magnitude only: 3x^2, x, 5
  (let ((m (abs c)))
    (format nil "~:[~a~;~*~]~@[~(~a~)~]~@[^~a~]"
            (and (= m 1) (> e 0)) m     ; hide a coefficient of 1
            (and (> e 0) v)
            (and (> e 1) e))))

(defun ->string (p &optional (v 'x))
  (if (null p) "0"
      (with-output-to-string (out)
        (loop for (e . c) in p
              for first = t then nil
              do (write-string (cond ((not first)
                                      (if (minusp c) " - " " + "))
                                     ((minusp c) "-")
                                     (t ""))
                               out)
                 (write-string (term->string e c v) out)))))

(defun integral->string (p &optional a b (v 'x))
  (flet ((show (limit) (case limit (:pi "π") (:e "e") (t limit))))
    (format nil "∫~@[[~{~a~^,~}]~](~a) d~(~a~)"
            (and a (list (show a) (show b)))
            (->string p v)
            v)))

;;; Examples
(let ((p (poly 3 -1 5))                 ; 3x^2 - x + 5
      (q (poly 1 2)))                   ; x + 2
  (format t "p          : ~a~%" (->string p))
  (format t "p + q      : ~a~%" (->string (p+ p q)))
  (format t "p - q      : ~a~%" (->string (p- p q)))
  (format t "p * q      : ~a~%" (->string (p* p q)))
  (format t "2p         : ~a~%" (->string (scale p 2)))
  (format t "degree, p(2): ~a, ~a~%" (degree p) (evaluate p 2))
  (format t "p', p'', p''': ~a | ~a | ~a~%"
          (->string (deriv p))
          (->string (deriv p 2))
          (->string (deriv p 3)))
  (format t "∫p, ∫∫p    : ~a | ~a~%"
          (->string (integ p))
          (->string (integ p 2)))
  (format t "~a = ~a~%" (integral->string p 0 1) (definite p 0 1))
  (format t "~a = ~,4f~%" (integral->string p 0 :pi) (definite p 0 :pi))
  (format t "x=1/6 critical? ~a  x=0? ~a~%"
          (critical-point-p p 1/6)
          (critical-point-p p 0)))
```

## How it works

- `normalize` keeps polynomials in canonical form: it sums coefficients per exponent in a hash table, drops zero coefficients, and sorts by descending exponent. Every constructor and arithmetic function calls it.
- `poly` builds a polynomial from coefficients highest-degree first: `(poly 3 -1 5)` means `3x^2 - x + 5`$.
- `p*` multiplies every term of one polynomial by every term of the other (add exponents, multiply coefficients) and lets `normalize` combine like terms. The canonical form keeps multiplication down to three lines.
- Coefficients are ordinary Lisp numbers, so ratios stay exact. The antiderivative of `3x^2`$ has coefficient `3/3 = 1`$, but the antiderivative of `-x`$ carries the rational `-\frac{1}{2}`$.
- `deriv` and `integ` take an optional repeat count: `(deriv p 3)` is the third derivative, computed by recursing on the single-step rule. The `unless (zerop e)` clause drops the constant term under `deriv`.
- `bound` accepts integration bounds as numbers or the keywords `:pi` and `:e`. Rational bounds (integers and ratios) stay exact, so `(definite p 0 1)` returns the exact rational `11/2`; only `:pi`, `:e`, and float bounds produce a double float. `:pi` uses `(float pi 1d0)`: the standard only promises that `pi` is a `long-float`, which some implementations make wider than a double (SBCL's happens to be a double), so the explicit conversion keeps every inexact bound in the same double-float precision on any Lisp.
- `critical-point-p` checks whether `p'(x) = 0`$ within a tolerance. For our quadratic, `p'(x) = 6x - 1 = 0`$ at `x = 1/6`$, and since `1/6` is an exact rational, the derivative evaluates to exactly zero.
- `->string` prints polynomials the way people write them: `3x^2 - x + 5`, not `3x^2 + -1x + 5`. `term->string` prints one term's *magnitude* and hides a coefficient of 1 on non-constant terms; `->string` adds the signs: a leading `-` for a negative first term, then ` + ` or ` - ` between terms. The `format` directive `~:[...~;...~]` picks one of two clauses based on a boolean, and `~@[...~]` prints a group only when its argument is non-nil, which is how the variable and exponent appear only when needed.

## Running it

```bash
$ sbcl --script symbolic-math.lisp
```

Actual output:

```text
p          : 3x^2 - x + 5
p + q      : 3x^2 + 7
p - q      : 3x^2 - 2x + 3
p * q      : 3x^3 + 5x^2 + 3x + 10
2p         : 6x^2 - 2x + 10
degree, p(2): 2, 15
p', p'', p''': 6x - 1 | 6 | 0
∫p, ∫∫p    : x^3 - 1/2x^2 + 5x | 1/4x^4 - 1/6x^3 + 5/2x^2
∫[0,1](3x^2 - x + 5) dx = 11/2
∫[0,π](3x^2 - x + 5) dx = 41.7794
x=1/6 critical? T  x=0? NIL
```

Check the ninth line against the symbolic answer:

```$
\int_0^1 (3x^2 - x + 5)\, dx = \left[ x^3 - \frac{1}{2} x^2 + 5x \right]_0^1 = 1 - \frac{1}{2} + 5 = \frac{11}{2}
```

The program agrees exactly: `11/2` is a Lisp ratio, not a rounded `5.5`. Arithmetic stays rational from the antiderivative (`-1/2x^2`, `5/2x^2` in the output) to the answer. Only the integral up to `:pi` needs floating point, because `\pi`$ is irrational.

## Using it

Use it to check calculus homework, generate exact examples for teaching, or as the symbolic core of a larger system. Natural extensions: polynomial long division (which pairs well with `p*`), composition `p(q(x))`$ built from `p*` and `p+`, rational functions as pairs of polynomials, or a `solve` for quadratic roots. The choice of representation (canonical alists) keeps every operation short, and it deserves as much study as the calculus.
