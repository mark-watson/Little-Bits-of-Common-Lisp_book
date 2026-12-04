# Bayesian inference

File: `bayes.lisp`

Fifteen lines of Lisp implement Bayes' theorem as a reusable update function, and the demo reproduces the well-known medical "base-rate fallacy" result.

Bayes' theorem computes the posterior probability of a hypothesis given evidence:

```$
P(H \mid E) = \frac{P(E \mid H) \, P(H)}{P(E)}
```

The program works with whole distributions: a distribution is an alist of `(hypothesis . probability)` pairs, and normalizing after each update takes care of the denominator `P(E)`$.

## The code

```lisp
;; sbcl --script bayes.lisp (Bayesian inference)

(defun bayes-normalize (dist)
  (let ((sum (reduce #'+ dist :key #'cdr)))
    (when (zerop sum)
      (error "The evidence has zero probability under every hypothesis"))
    (mapcar (lambda (p) (cons (car p) (/ (cdr p) sum))) dist)))

(defun bayes-update (dist evidence likelihood-fn)
  (bayes-normalize
   (mapcar (lambda (p)
             (cons (car p)
                   (* (cdr p)
                      (funcall likelihood-fn (car p) evidence))))
           dist)))

(defun map-hypothesis (dist)
  (when (null dist) (error "MAP of an empty distribution"))
  (reduce (lambda (a b) (if (> (cdr a) (cdr b)) a b)) dist))

;; Demo: Medical screening base-rate fallacy
;; Disease prevalence: 1%. Test: 95% sensitivity (true +), 5% false +
(let* ((prior '((has-disease . 0.01) (healthy . 0.99)))
       (likelihood (lambda (hyp test-result)
                     (case hyp
                       (has-disease (if (eq test-result '+) 0.95 0.05))
                       (healthy
                        (if (eq test-result '+) 0.05 0.95)))))
       (post1 (bayes-update prior '+ likelihood))
       (post2 (bayes-update post1 '+ likelihood)))
  (format t "Prior:         ~{~a: ~,4f~^, ~}~%"
          (mapcan (lambda (p) (list (car p) (cdr p))) prior))
  (format t "After 1st (+): ~{~a: ~,4f~^, ~}  -> MAP: ~a~%"
          (mapcan (lambda (p) (list (car p) (cdr p))) post1)
          (car (map-hypothesis post1)))
  (format t "After 2nd (+): ~{~a: ~,4f~^, ~}  -> MAP: ~a~%"
          (mapcan (lambda (p) (list (car p) (cdr p))) post2)
          (car (map-hypothesis post2))))
```

## How it works

- `bayes-update` multiplies each prior probability by the likelihood of the evidence under that hypothesis, then `bayes-normalize` divides by the total so the probabilities sum to one again. That multiply-then-normalize pair *is* Bayes' theorem. If the total is zero (evidence that every hypothesis rules out), no posterior exists, so `bayes-normalize` signals an error instead of dividing by zero.
- The caller passes the likelihood as a function, so the same updater works for any hypothesis and evidence types.
- `map-hypothesis` returns the most probable pair, the maximum a posteriori (MAP) estimate. It returns the whole `(hypothesis . probability)` pair, not just the probability, so it uses a two-argument `lambda` with `reduce` rather than `(reduce #'max dist :key #'cdr)`, which would return only the winning number. An empty distribution has no MAP estimate, so the function says so explicitly instead of letting `reduce` call the `lambda` with no arguments and fail with a confusing argument-count error.
- `reduce` with `:key #'cdr` sums the probabilities without a loop; the `~{...~^, ~}` format directive prints the alist as a comma-separated list.

## Running it

```bash
$ sbcl --script bayes.lisp
```

Actual output:

```text
Prior:         HAS-DISEASE: 0.0100, HEALTHY: 0.9900
After 1st (+): HAS-DISEASE: 0.1610, HEALTHY: 0.8390  -> MAP: HEALTHY
After 2nd (+): HAS-DISEASE: 0.7848, HEALTHY: 0.2152  -> MAP: HAS-DISEASE
```

The second line shows the fallacy: even after a positive result from a "95% accurate" test, a patient with a disease that affects 1% of people probably does *not* have it, because the posterior is only about 16%:

```$
P(D \mid +) = \frac{0.95 \cdot 0.01}{0.95 \cdot 0.01 + 0.05 \cdot 0.99} \approx 0.161
```

Using that posterior as the prior for a second, independent positive test (`post2`) raises the probability to about 78%.

## Using it

Swap in your own hypotheses and likelihoods: spam classification, sensor fusion, diagnosis with more than two hypotheses. One caveat: sequential `bayes-update` calls assume each piece of evidence is conditionally independent given the hypothesis, so correlated evidence (say, the same test run twice) makes the posterior overconfident.
