---
title: Hadouken
layout: one-column
---

Hadouken
========

Hadouken is a todo manager for GNU Emacs using the todo.txt file
format. Hadouken is for people who like to sort, categorize and view
their todos in various different ways, and then eventually, maybe, do
them.

If you don't know the todo.txt format, you can find a complete primer
at <https://github.com/todotxt/todo.txt>.

![Street Fighter Hadouken](screenshots/street-fighter.jpg)

Features
--------

The entry point for Hadouken is the `hadouken` command. You can bind
this to something like `C-c a`. This will get or create the Hadouken
buffer where other commands are run.

Instead of working with the todo.txt file buffer directly, Hadouken
treats the file like a database and performs all interaction via
various views. The available views are:

 - Project (`P`)
 - Context (`C`)
 - Priority (`Y`)
 - Agenda (`A`)
 - Search (`S`)
 - Uncategorized (Inbox) (`I`)
 - All Todos (`L`)

Commands to modify todos:

 - Add a todo (`a`)
 - Toggle a todo's done state (`d`)
 - Toggle showing done todos (`t`)
 - Set/clear a todo's project (`+`)
 - Set/clear a todo's context (`@`)
 - Set/clear a todo's priority (`y`)
 - Save the todo.txt file (`s`)
 - Kill a todo (`k`)
 - Undo modifications (`u`)

Commands to select project or context (depending on view):

 - Next project or context (`]`)
 - Previous project or context (`[`)
 - Select the project or context (`\`)

For a full list of functions and key-bindings, use `?`.

For a full list of options use `M-x customize-group RET hadouken`.

Requirements
------------

 - Emacs 24.4
 - seq 2.20 (part of Emacs 25 and later)

AI Policy
---------

This project contains no Ai-generated code. AI was used to answer
various questions.
