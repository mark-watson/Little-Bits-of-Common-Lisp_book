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
