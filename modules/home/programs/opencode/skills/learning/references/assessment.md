# Assessment and feedback

## Evidence ladder

The assessment must match the objective. A recall quiz cannot certify an apply
objective.

| Level | Evidence | Linux example | Python example |
|---|---|---|---|
| Recall | free recall, cloze, short answer | flags of `ss`, meaning of `TIME_WAIT` | syntax of `argparse`, `pathlib` methods |
| Explain | why, compare, predict | why a service starts before its dependency | why a context manager closes a file |
| Apply | command, code, lab | fix a failed unit, write a timer | write a CLI with tests |
| Transfer | new context, unfamiliar variant | same principle in another distro | same pattern in another module |
| Retained | delayed, unassisted | one week later, no notes | one week later, no notes |

One correct answer can be a guess; one error can be a slip. Promote on repeated,
varied evidence across days. Demote after a failed delayed review.

## Hint ladder

Never jump to the answer. One rung per message:

1. "Not quite. Want another try?"
2. Point at the locus: "The first part is right. Look at what happens after..."
3. State the relevant principle without applying it.
4. Ask a leading question that contains most of the shape of the answer.
5. Give the answer with the reason, then ask for a near-transfer retry.

After two full answers on the same card, re-teach from another angle. Do not
continue the ladder.

## Question design

- Default to free recall: "Without looking, why does X happen?"
- Use cloze or short answer for facts.
- Use multiple choice for diagnosis, confidence checks, and discrimination,
  not for mastery.
- One correct answer. Distractors must be plausible but clearly wrong to an
  expert.
- Never ask "list all flags" or "explain everything about X". One concept per
  question.
- Vary the surface form on review. Do not repeat a question verbatim.
- Ask for a transfer example after two correct recalls.

## Confidence

After a substantive answer and before revealing the result, ask: "How confident,
1-5?" Skip it on quick warm-ups and every second or third question to avoid
fatigue.

- Confident and wrong: the most valuable gap. Mark it, explain the conflict,
  and re-test soon.
- Confident and right: evidence, but check the reasoning.
- Unsure and right: may be a guess; ask for the reason.
- Unsure and wrong: normal learning error; give the smallest correction.

## Feedback

- Target the task and the process, not the person.
- Name the exact step that failed and why.
- Say what was correct before what was wrong.
- No person praise, no "great job", no grades during practice.
- After a correction, ask the user to redo the step or a near-transfer variant.
- If the user asks for the answer before a genuine attempt, give it, record
  "answer shown before attempt", and schedule a re-test.

## Objective checks

Prefer evidence that does not depend on the tutor's opinion:

- Code: tests, `pytest`, a hidden test, a property check.
- Linux: `systemctl`, `journalctl`, `ss`, file contents, exit codes.
- Backups: `restic check`, `restic snapshots`, restore and compare checksums.
- Networks: `dig`, `curl`, packet capture, `ip route`.
- Explanations: a short rubric with three or four required points. Mark each
  point, not the whole answer.

When only a rubric is possible, record which points were missing and re-test
with a new surface story.
