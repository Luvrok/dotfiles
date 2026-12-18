---
description: Review the uncommitted changes for bugs
---

Run `git diff HEAD` and review the uncommitted changes. Look for bugs, wrong
logic, broken edge cases and security problems; read the surrounding code
where the diff is not enough.

List each finding with file:line, what breaks and how, most serious first.
Skip style nits. If you find nothing, say so. Do not edit any files.
$ARGUMENTS
