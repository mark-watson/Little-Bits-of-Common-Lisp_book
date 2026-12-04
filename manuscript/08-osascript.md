# Automating macOS with AppleScript

File: `osascript.lisp`

macOS exposes Mail, Calendar, Reminders, Messages, and Safari to AppleScript, and the `osascript` utility runs AppleScript from the command line. From Lisp, each of those apps is one `uiop:run-program` call away.

## The code

```lisp
;;;; osascript.lisp -- tiny macOS automation via osascript.
;;;; A library, not a script: (load "osascript.lisp") in a REPL,
;;;; then try the calls in the Examples comment at the bottom.
;;;; Needs Automation permission for your terminal:
;;;; System Settings > Privacy & Security.
;;;; READ-RECENT-IMESSAGES also needs Full Disk Access; SAFARI-LOGIN
;;;; needs Safari > Develop > Allow JavaScript from Apple Events.
;;;; Keep credentials out of this file.
(require :uiop)

(defun osascript (script)
  "Run SCRIPT, passed on stdin so it (and any password in it) never
appears in the process table."
  (multiple-value-bind (out err code)
      (uiop:run-program (list "osascript")
                        :input (make-string-input-stream script)
                        :output :string
                        :error-output :string
                        :ignore-error-status t)
    (flet ((trim (s) (string-trim '(#\Space #\Newline #\Return) s)))
      (if (zerop code)
          (trim out)
          (error "osascript: ~a" (trim err))))))

;;; ~S quotes Lisp strings as valid AppleScript and JavaScript literals.
(defun mail-unread-count ()
  (parse-integer
   (osascript
    "tell application \"Mail\" to return unread count of inbox")))

(defun get-todays-events ()
  (remove ""
          (uiop:split-string
           (osascript "tell application \"Calendar\"
  set t0 to current date
  set time of t0 to 0
  set out to {}
  repeat with c in calendars
    set out to out & (summary of every event of c ¬
      whose start date >= t0 and start date < t0 + days)
  end repeat
  set AppleScript's text item delimiters to \"|\"
  return out as string
end tell") :separator "|") :test #'string=))

(defun send-imessage (phone message)
  (osascript
   (format nil
    (concatenate
     'string
     "tell application \"Messages\" to send ~S to buddy ~S "
     "of (1st service whose service type = iMessage)")
    message phone)))

(defun add-reminder (name)
  (osascript
   (format nil
    (concatenate
     'string
     "tell application \"Reminders\" to return id of "
     "(make new reminder with properties {name:~S})")
    name)))

(defun read-recent-imessages (&optional (limit 5))
  (check-type limit (integer 1))
  (let ((db (namestring
             (merge-pathnames "Library/Messages/chat.db"
                              (user-homedir-pathname))))
        (sql (format nil
              (concatenate
               'string
               "SELECT m.is_from_me, h.id AS sender, m.text "
               "FROM message m LEFT JOIN handle h ON "
               "m.handle_id = h.ROWID WHERE m.text IS NOT NULL "
               "ORDER BY m.date DESC LIMIT ~d;")
              limit)))
    (multiple-value-bind (out err code)
        (uiop:run-program (list "sqlite3" "-json" db sql)
                          :output :string
                          :error-output :string
                          :ignore-error-status t)
      (if (zerop code)
          out
          (error "sqlite3 (Full Disk Access?): ~a"
                 (string-trim '(#\Space #\Newline) err))))))

(defun safari-login (url user password
                     &key (user-id "username")
                          (password-id "password")
                          (form-id "login-form")
                          (timeout 30))
  (let ((js (format nil
             (concatenate
              'string
              "document.getElementById(~S).value = ~S; "
              "document.getElementById(~S).value = ~S; "
              "document.getElementById(~S).submit();")
             user-id user password-id password form-id)))
    (osascript (format nil "tell application \"Safari\"
  set d to make new document with properties {URL:~S}
  repeat ~d times
    delay 0.5
    if (do JavaScript \"document.readyState\" in d) is \"complete\" then
      return (do JavaScript ~S in d)
    end if
  end repeat
end tell
error \"Safari page did not load within ~d seconds\""
                       url (* 2 timeout) js timeout))))

;;; Examples
;; (osascript "return 1 + 10")
;; (mail-unread-count)
;; (get-todays-events)
;; (add-reminder "Buy milk")
;; (send-imessage "+15551234567" "Hello from Lisp")
;; (read-recent-imessages 3)
;; (safari-login "https://leanpub.com/author/royalties/summary"
;;               (uiop:getenv "LEANPUB_USER")
;;               (uiop:getenv "LEANPUB_PASSWORD"))
```

## How it works

- `osascript` (the Lisp function) captures stdout, stderr, and the exit code with `multiple-value-bind`; a non-zero exit signals a Lisp error that carries AppleScript's own error message.
- The script goes to the `osascript` program on standard input, not as an `-e` argument. Command-line arguments are visible to every user through `ps`, and `safari-login` builds a script that contains your password; with `:input`, no credential ever appears in the process table. (`uiop:run-program` treats a string `:input` as a file name, hence `make-string-input-stream`.)
- The `~S` format directive handles quoting in this file: it prints a Lisp string as a quoted, escaped string literal, which is *also* valid AppleScript (and JavaScript) syntax. That makes it safe to insert strings into scripts.
- `get-todays-events` shows a common AppleScript pattern: build a list, set `text item delimiters` to a separator, return the list as a string, then split it in Lisp with `uiop:split-string`.
- `send-imessage` uses the older `buddy`/`service` terms from the Messages scripting dictionary. Recent macOS releases also accept the newer `participant`/`account` terms; if your version rejects `buddy`, open the Messages dictionary in Script Editor and adjust the one line.
- `read-recent-imessages` skips AppleScript and queries the Messages SQLite database with `sqlite3 -json`, which is why it needs Full Disk Access. `check-type` guards the `limit` parameter that the function inserts into the SQL. Like `osascript`, it checks the exit code: without Full Disk Access, `sqlite3` fails with `authorization denied`, and the function signals that message (with a hint about Full Disk Access) instead of quietly returning nothing. On recent macOS versions, many message bodies sit in the binary `attributedBody` column with `text` set to `NULL`, so the query misses some messages. The function returns the raw JSON string to keep the file free of Quicklisp dependencies; parse it with `jzon` if you have it loaded.
- `safari-login` opens a page, checks `document.readyState` every half second until the page loads (or signals an error after `timeout` seconds), then runs JavaScript that fills in the username and password fields and submits the form.

## Running it

This is the one file in the book that is a library rather than a script: load it in a REPL, since the examples at the bottom are comments. Grant your terminal Automation permission (macOS asks the first time), grant Full Disk Access for `read-recent-imessages`, and turn on *Safari → Develop → Allow JavaScript from Apple Events* for `safari-login`.

```lisp
* (load "osascript.lisp")
* (osascript "return 1 + 10")
"11"
```

I ran the call above, and `"11"` is its real output. The other functions appear as calls, not transcripts, because their results depend on your machine's state (inbox count, today's calendar) or change it (sending a message, adding a reminder), so try them in your own REPL.

## Using it

Use this chapter as a template: you can wrap any AppleScript you find online the same way. Keep credentials in environment variables (as the last example shows), not in source. These functions combine well with the LLM chapters: summarize today's calendar, send yourself an iMessage when a script finishes, or check your Leanpub royalties on a schedule.
