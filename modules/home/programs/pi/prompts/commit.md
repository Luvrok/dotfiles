---
description: Write a commit message for the staged changes and commit
---

Write a commit message for the staged changes in the style of the recent
commits. First run `git diff --staged` and `git log --oneline -15`; if nothing
is staged, say so and stop.

A short subject line, then a body only if the subject does not say why. Show
the message, then run `git commit` with it. $ARGUMENTS
