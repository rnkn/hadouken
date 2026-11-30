;;; hadouken.el --- Major mode for working with a todo.txt file  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Paul W. Rankin

;; Author: Paul W. Rankin <rnkn@rnkn.xyz>
;; Keywords: text, convenience
;; Version: 0.1.0
;; Package-Requires: ((emacs "24.4") (seq "2.20"))
;; URL: https://codeberg.org/rnkn/hadouken

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Hadouken
;; ========

;; Hadouken is a todo manager for GNU Emacs using the todo.txt file
;; format. Hadouken is for people who like to sort, categorize and view
;; their todos in various different ways, and then eventually, maybe, do
;; them.

;; If you don't know the todo.txt format, you can find a complete primer
;; at <https://github.com/todotxt/todo.txt>.

;; Features
;; --------

;; The entry point for Hadouken is the hadouken command. You can bind
;; this to something like C-c a. This will get or create the Hadouken
;; buffer where other commands are run.

;; Instead of working with the todo.txt file buffer directly, Hadouken
;; treats the file like a database and performs all interaction via
;; various views. The available views are:

;;  - Project (o)
;;  - Context (c)
;;  - Priority (y)
;;  - Agenda (a)
;;  - Search (s)
;;  - Uncategorized (Inbox) (i)
;;  - All Todos (l)

;; Commands to modify todos:

;;  - Add a todo (A)
;;  - Toggle a todo's done state (d)
;;  - Toggle showing done todos (t)
;;  - Set/clear a todo's project (+)
;;  - Set/clear a todo's context (@)
;;  - Set/clear a todo's priority (()
;;  - Kill a todo (K)
;;  - Undo modifications (u)
;;  - Save the todo.txt file (C-x C-s)

;; Commands to select project or context (depending on view):

;;  - Next project or context (])
;;  - Previous project or context ([)
;;  - Select the project or context (\)

;; For a full list of functions and key-bindings, use ?.

;; For a full list of options use M-x customize-group RET hadouken.

;; Requirements
;; ------------

;;  - Emacs 24.4
;;  - seq 2.20 (part of Emacs 25 and later)

;; AI Policy
;; ---------

;; This project contains no Ai-generated code. AI was used to answer
;; various questions.

;;; Code:

(defgroup hadouken ()
  "Options for `hadouken-mode'."
  :prefix "hadouken-"
  :group 'text)

(defcustom hadouken-todo-file
  "~/todo.txt"
  "Location for todo.txt file."
  :type 'file
  :group 'hadouken)

(defcustom hadouken-show-done
  nil
  "If non-nil, display done tasks."
  :type 'boolean
  :group 'hadouken)

(defcustom hadouken-add-done-date
  t
  "If non-nil, add a completion date when marking a todo as done."
  :type 'boolean
  :group 'hadouken)

(defvar hadouken-buffer "*Hadouken*"
  "Name of `hadouken-mode' buffer.")

(defvar hadouken-search nil
  "Query string for `hadouken-view-search'.")

(defvar hadouken-projects nil
  "List of projects found by `hadouken-get-todos'.")

(defvar hadouken-selected-project nil
  "Currently selected project for `hadouken-view-project'.")

(defvar hadouken-contexts nil
  "List of contexts found by `hadouken-get-todos'.")

(defvar hadouken-selected-context nil
  "Currently selected context for `hadouken-view-project'.")

(defvar hadouken-view 'all
  "Currently selected view for `hadouken'.
Available views are:

    project
    context
    priority
    agenda
    search
    uncategorized
    all")

(defun hadouken-get-todos ()
  "Retrieve and parse todos in `hadouken-todo-file'.
Todos take the form:

    ((pos POS) (done DONE) (priority PRIORITY) (project PROJECT)
     (context CONTEXT) (due DUE) (desc DESC))"
  (let (todos projects contexts)
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char (point-min))
      (while (< (point) (point-max))
        (let (pos done priority project context due desc)
          (while (and (bolp) (eolp)) (forward-line 1))
          (setq pos (point))
          (when (looking-at "^\\(x\\)? *\\(.+\\)$")
            (setq done (if (match-string 1) t nil))
            (setq desc (match-string-no-properties 2)))
          (when (looking-at "^\\(x \\)?(\\([A-Z]\\))")
            (setq priority (match-string-no-properties 2)))
          (when (looking-at ".*\\+\\([a-zA-Z0-9]+\\)")
            (push (match-string-no-properties 1) projects)
            (setq project (match-string-no-properties 1)))
          (when (looking-at ".*@\\([a-zA-Z0-9]+\\)")
            (push (match-string-no-properties 1) contexts)
            (setq context (match-string-no-properties 1)))
          (when (looking-at ".*due:\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)")
            (setq due (match-string-no-properties 1)))
          (push (list (cons 'pos pos)
                      (cons 'done done)
                      (cons 'priority priority)
                      (cons 'project project)
                      (cons 'context context)
                      (cons 'due due)
                      (cons 'desc desc))
                todos)
          (forward-line 1)))
      (setq hadouken-projects (seq-uniq projects))
      (setq hadouken-contexts (seq-uniq contexts)))
    todos))

(defun hadouken-insert-todo (todo)
  "Insert a todo based on parsed TODO sexp."
  (insert (format "[%s] %s\n"
                  (if (cdr (assq 'done todo)) "x" " ")
                  (cdr (assq 'desc todo))))
  (put-text-property (line-beginning-position 0) (line-end-position)
                     'hadouken-pos (cdr (assq 'pos todo))))

(defun hadouken-refresh ()
  "Refresh `hadouken-buffer' based on `hadouken-view'."
  (interactive)
  (with-silent-modifications
    (let ((inhibit-read-only t)
          (x (point))
          (todos (hadouken-get-todos)))
      (erase-buffer)
      (unless hadouken-show-done
        (setq todos (seq-remove (lambda (todo) (cdr (assq 'done todo))) todos)))
      (cond
       ((eq hadouken-view 'project)
        (unless hadouken-selected-project
          (setq hadouken-selected-project (car hadouken-projects)))
        (setq header-line-format (format "Hadouken: Todos in Project: %s" hadouken-selected-project))
        (setq todos (reverse todos))
        (while todos
          (let ((todo (pop todos))
                project)
            (setq project (cdr (assq 'project todo)))
            (when (and project (string-equal project hadouken-selected-project))
              (hadouken-insert-todo todo)))))
       ((eq hadouken-view 'context)
        (unless hadouken-selected-context
          (setq hadouken-selected-context (car hadouken-contexts)))
        (setq header-line-format (format "Hadouken: Todos in Context: %s" hadouken-selected-context))
        (setq todos (reverse todos))
        (while todos
          (let ((todo (pop todos))
                context)
            (setq context (cdr (assq 'context todo)))
            (when (and context (string-equal context hadouken-selected-context))
              (hadouken-insert-todo todo)))))
       ((eq hadouken-view 'priority)
        (setq todos
              (seq-sort (lambda (a b)
                          (string< (cdr (assq 'priority a)) (cdr (assq 'priority b))))
                        todos))
        (goto-char (point-min))
        (setq header-line-format "Hadouken: Todos by Priority")
        (while todos
          (let ((todo (pop todos)))
            (when (cdr (assq 'priority todo))
              (hadouken-insert-todo todo)))))
       ((eq hadouken-view 'agenda)
        (setq todos
              (seq-sort (lambda (a b)
                          (string< (cdr (assq 'due a)) (cdr (assq 'due b))))
                        todos))
        (goto-char (point-min))
        (setq header-line-format "Hadouken: Agenda")
        (while todos
          (let ((todo (pop todos)))
            (when (cdr (assq 'due todo))
              (hadouken-insert-todo todo)))))
       ((eq hadouken-view 'search)
        (setq todos
              (seq-filter
               (lambda (todo) (string-match hadouken-search (cdr (assq 'desc todo))))
               todos))
        (setq header-line-format (format "Hadouken: Search: %s" hadouken-search))
        (setq todos (reverse todos))
        (while todos
          (let ((todo (pop todos)))
            (hadouken-insert-todo todo))))
       ((eq hadouken-view 'uncategorized)
        (setq header-line-format "Hadouken: Uncategorized Todos (Inbox)")
        (setq todos (reverse todos))
        (while todos
          (let ((todo (pop todos))
                project)
            (setq project (cdr (assq 'project todo)))
            (when (not project)
              (hadouken-insert-todo todo)))))
       ((eq hadouken-view 'all)
        (setq header-line-format "Hadouken: All Todos")
        (setq todos (reverse todos))
        (while todos
          (let ((todo (pop todos)))
            (hadouken-insert-todo todo)))))
      (goto-char x))))

(defun hadouken-next (neg)
  "Cycle display of project or context depending on view.
If `hadouken-view' is `project', cycle `hadouken-selected-project' to
next value of `hadouken-projects'.

If `hadouken-view' is `context', cycle `hadouken-selected-context' to
next value of `hadouken-contexts'.

With argument NEG, cycle to previous."
  (interactive "P")
  (let (list selected)
    (cond ((eq hadouken-view 'project)
           (setq list hadouken-projects)
           (setq selected 'hadouken-selected-project))
          ((eq hadouken-view 'context)
           (setq list hadouken-contexts)
           (setq selected 'hadouken-selected-context))
          (t
           (user-error "Command not available in this view")))
    (let ((nth (seq-position list (symbol-value selected)))
          next)
      (if (not nth)
          (set selected (car list))
        (setq next (+ nth (if neg -1 1)))
        (if (< next 0)
            (set selected (car (last list)))
          (set selected (elt list next)))))
  (hadouken-refresh)))

(defun hadouken-previous ()
  "Call `hadouken-next' with non-nil argument NEG."
  (interactive)
  (hadouken-next t))

(defun hadouken-select (project-or-context)
  "Select the project or context depending on view.
If `hadouken-view' is `project', set `hadouken-selected-project' to
PROJECT-OR-CONTEXT.

If `hadouken-view' is `context', set `hadouken-selected-context' to
PROJECT-OR-CONTEXT."
  (interactive
   (list
    (let (prompt collection)
      (cond ((eq hadouken-view 'project)
             (setq prompt "Project: ")
             (setq collection hadouken-projects))
            ((eq hadouken-view 'context)
             (setq prompt "Context: ")
             (setq collection hadouken-contexts))
            (t
             (user-error "Command not available in this view")))
      (completing-read prompt collection))))
  (let ((selected
         (cond ((eq hadouken-view 'project)
                'hadouken-selected-project)
               ((eq hadouken-view 'context)
                'hadouken-selected-context))))
    (set selected project-or-context))
  (hadouken-refresh))

(defun hadouken-toggle-done ()
  "Toggle the done state of the todo at point.
If `hadouken-add-done-date' is non-nil, add date in the format
YYYY-MM-DD when setting to done."
  (interactive)
  (let ((pos (get-text-property (point) 'hadouken-pos)))
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char pos)
      (beginning-of-line)
      (if (re-search-forward "^\\(x +\\)\\(([A-Z]) +\\)?\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\} +\\)?" (line-end-position) t)
          (progn
            (replace-match "" nil nil nil 1)
            (replace-match "" nil nil nil 3))
        (beginning-of-line)
        (insert "x ")
        (re-search-forward "\\(([A-Z]) +\\)" (line-end-position) t)
        (if hadouken-add-done-date
            (insert (format-time-string "%F "))))))
  (hadouken-refresh))

(defun hadouken-set-project (project)
  "Set the project tag of the todo at point to PROJECT."
  (interactive
   (list (completing-read "Project: " hadouken-projects)))
  (let ((pos (get-text-property (point) 'hadouken-pos))
        (case-fold-search nil))
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char pos)
      (beginning-of-line)
      (if (re-search-forward ".*?\\( *\\+[A-Za-z0-9]+ *\\)" (line-end-position) t)
          (replace-match "" nil nil nil 1))
      (end-of-line)
      (unless (string-empty-p project)
        (insert (format " +%s" project)))))
  (hadouken-refresh))

(defun hadouken-set-context (context)
  "Set the context tag of the todo at point to CONTEXT."
  (interactive
   (list (completing-read "Context: " hadouken-contexts)))
  (let ((pos (get-text-property (point) 'hadouken-pos))
        (case-fold-search nil))
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char pos)
      (beginning-of-line)
      (if (re-search-forward ".*?\\( *@[A-Za-z0-9]+ *\\)" (line-end-position) t)
          (replace-match "" nil nil nil 1))
      (end-of-line)
      (unless (string-empty-p context)
        (insert (format " @%s" context)))))
  (hadouken-refresh))

(defun hadouken-set-priority (priority)
  "Set the priority tag of the todo at point to PRIORITY."
  (interactive
   (list
    (read-char-choice "Priority (A-Za-z, RET for none): "
                      (cons ?\r (number-sequence ?A ?z)))))
  (setq priority (if (= priority ?\r) "" (char-to-string priority)))
  (let ((pos (get-text-property (point) 'hadouken-pos))
        (case-fold-search nil))
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char pos)
      (beginning-of-line)
      (if (re-search-forward "^\\(x +\\)?\\(([A-Z]) +\\)" (line-end-position) t)
          (replace-match "" nil nil nil 2))
      (unless (string-empty-p priority)
        (insert (format "(%s) " (upcase priority))))))
  (hadouken-refresh))

(defun hadouken-goto-todo ()
  "Goto todo at point in `hadouken-todo-file'."
  (interactive)
  (if (eobp)
      (progn
        (find-file hadouken-todo-file)
        (goto-char (point-max)))
    (let ((pos (get-text-property (point) 'hadouken-pos)))
      (find-file hadouken-todo-file)
      (goto-char pos))))

(defun hadouken-toggle-show-done ()
  "Toggle visibility of done todos."
  (interactive)
  (setq hadouken-show-done (not hadouken-show-done))
  (hadouken-refresh))

(defun hadouken-view-priority ()
  "View todos with priority sorted from high to low."
  (interactive)
  (setq hadouken-view 'priority)
  (hadouken-refresh))

(defun hadouken-view-context ()
  "View todos by single context."
  (interactive)
  (setq hadouken-view 'context)
  (hadouken-refresh))

(defun hadouken-view-project ()
  "View todos by single project.
Use `hadouken-next-project' and `hadouken-previous-project' to cycle
selected project."
  (interactive)
  (setq hadouken-view 'project)
  (hadouken-refresh))

(defun hadouken-view-agenda ()
  "View todos with a due date, sorted by earliest to latest."
  (interactive)
  (setq hadouken-view 'agenda)
  (hadouken-refresh))

(defun hadouken-view-search (search)
  "View todos matching SEARCH."
  (interactive "sSearch: ")
  (setq hadouken-search search)
  (setq hadouken-view 'search)
  (hadouken-refresh))

(defun hadouken-view-uncategorized ()
  "View todos without a project tag."
  (interactive)
  (setq hadouken-view 'uncategorized)
  (hadouken-refresh))

(defun hadouken-view-all ()
  "View all todos."
  (interactive)
  (setq hadouken-view 'all)
  (hadouken-refresh))

(defun hadouken-add-todo (desc)
  "Add todo with description DESC to `hadouken-todo-file'."
  (interactive "sTodo: ")
  (with-current-buffer (find-file-noselect hadouken-todo-file)
    (goto-char (point-max))
    (unless (and (bolp) (eolp)) (insert "\n"))
    (insert desc))
  (hadouken-refresh))

(defun hadouken-kill-todo ()
  "Delete todo at point from `hadouken-todo-file'."
  (interactive)
  (let ((pos (get-text-property (point) 'hadouken-pos)))
    (with-current-buffer (find-file-noselect hadouken-todo-file)
      (goto-char pos)
      (delete-region (line-beginning-position) (line-beginning-position 2))))
  (hadouken-refresh))

(defun hadouken-undo ()
  "Call `undo' in `hadouken-todo-file'."
  (interactive)
  (with-current-buffer (find-file-noselect hadouken-todo-file)
    (undo))
  (hadouken-refresh))

(defun hadouken-save-file ()
  "Save `hadouken-todo-file' to disk."
  (interactive)
  (with-current-buffer (find-file-noselect hadouken-todo-file)
    (save-buffer)))

;;;###autoload
(defun hadouken ()
  "Switch to `hadouken-buffer' and populate with current `hadouken-view'."
  (interactive)
  (switch-to-buffer (get-buffer-create hadouken-buffer))
  (hadouken-mode)
  (hadouken-refresh))



(defvar hadouken-font-lock-keywords
  '(("^\\[ \\] (A).*" 0 'bold t)
    ("^\\[x\\].*" 0 'shadow t)))

(defvar hadouken-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "p") #'previous-line)
    (define-key map (kbd "n") #'next-line)
    (define-key map (kbd "g") #'hadouken-refresh)
    (define-key map (kbd "[") #'hadouken-previous)
    (define-key map (kbd "]") #'hadouken-next)
    (define-key map (kbd "\\") #'hadouken-select)
    (define-key map (kbd "d") #'hadouken-toggle-done)
    (define-key map (kbd "A") #'hadouken-add-todo)
    (define-key map (kbd "K") #'hadouken-kill-todo)
    (define-key map (kbd "u") #'hadouken-undo)
    (define-key map (kbd "+") #'hadouken-set-project)
    (define-key map (kbd "@") #'hadouken-set-context)
    (define-key map (kbd "(") #'hadouken-set-priority)
    (define-key map (kbd "t") #'hadouken-toggle-show-done)
    (define-key map (kbd "o") #'hadouken-view-project)
    (define-key map (kbd "i") #'hadouken-view-uncategorized)
    (define-key map (kbd "y") #'hadouken-view-priority)
    (define-key map (kbd "c") #'hadouken-view-context)
    (define-key map (kbd "a") #'hadouken-view-agenda)
    (define-key map (kbd "s") #'hadouken-view-search)
    (define-key map (kbd "l") #'hadouken-view-all)
    (define-key map (kbd "RET") #'hadouken-goto-todo)
    (define-key map (kbd "C-x C-s") #'hadouken-save-file)
    map)
  "Mode map for `hadouken-mode'.")

(define-derived-mode hadouken-mode special-mode "Hadouken"
  "Major mode for working with a todo.txt file."
  :group 'hadouken
  (setq font-lock-defaults (list hadouken-font-lock-keywords t)))

(provide 'hadouken)
;;; hadouken.el ends here
