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
