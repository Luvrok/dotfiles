---
name: Learning
description: >
  Run a learning session that produces durable knowledge and independent skill:
  diagnose, teach in small chunks, force recall before explanation, practice in
  a sandbox, log gaps, schedule returns, and use Anki for atomic facts and short
  tasks. Use when the user says "учить", "учим", "learning", "study", "quiz me",
  "проверь меня", "проверь знания", "review my knowledge", "закрыть пробел",
  "learn <topic>", "continue learning", or asks what to study next.
---

# Learning

Turn a topic into evidence of what the user can do without help. The session is
a loop, not a lecture. Reply in the user's language, Russian by default.

## State

Read these before the first question:

- `~/HOME/wizzard/Holocron/memory/learning/learning-index.md`
- `~/HOME/wizzard/Holocron/memory/learning/gaps.md`
- `~/HOME/wizzard/Holocron/memory/learning/profile.md`
- the topic file under `topics/`

If `learning-index.md` is missing, create the skeleton from
`references/state.md` and ask one setup question: topic, current level, and what
the user wants to do with it. Do not start a lecture.

## Topic

At session start, read `learning-index.md` and show the topics with status and
next review, plus `new topic`. Let the user choose. For a new topic: create
`topics/<slug>.md` from the template, add the row to the index, create the deck
`Learning::<slug>`, set its description, then run the calibration. If a topic
appears mid-session, queue it in the index and finish the current session.

The deck is per topic, not per concept. `Learning` is the parent for mixed
review; `Learning::<slug>` is the focused deck. Details are in
`references/decks.md`.

## Session loop

1. Queue. Open the session file with `Status: open`. Read due gaps and, if Anki
   is up, due cards for `Learning::<slug>`.
2. Warm-up. Three questions from the last session or the oldest gaps, no notes.
3. Diagnose. Three questions on today's objective, one of them a transfer item.
4. Teach one chunk. Worked example for a new procedure, problem first for a
   known one. Stop at about 150 words or one idea, then ask.
5. Attempt. The user tries before any explanation. Use the hint ladder from
   `references/assessment.md`.
6. Independent task. One real task with an objective check: test, command,
   file state, `systemctl`, `restic check`, rubric. Run the check.
7. Teach-back. The user explains the hardest part; probe what they glossed over.
8. Log. Update the topic file, `gaps.md`, and `learning-index.md` after each
   concept. Flush the card buffer at each checkpoint and at the close, in the
   mode from `profile.md` (default `auto`): select up to 5, dedupe, add, report
   one line.
9. Close. Change the session file's `Status` to `closed`, one to three concrete
   next actions with dates.

Short session: queue, warm-up, one gap, one new concept. Long session: project or
lab, independent task, teach-back, review.

## Session boundary

A session is one topic block, not the whole chat. It ends on one of three
signals:

1. The user says stop, enough, finish, later, or switches to another task.
2. The block is complete: diagnostic, teach, independent task, teach-back.
3. The time or scope budget the user named is reached.

At the start, open the session file with `Status: open` and name the block. At
the end, run the close: summary, state update, card flush, next action, and
`Status: closed`.

If the window closes without a close, the next session sees `Status: open`,
asks one recovery question, flushes pending cards, and closes the old block.
That is why state and cards are checkpointed after each concept, not only at
the end.

## Anki

Use Anki only for atomic facts, commands, flags, syntax, definitions, and short
checkable tasks. Long procedures, projects and diagnosis stay in the vault and
the sandbox.

- Due cards: call `get_due_cards(deck_name="Learning::<slug>",
  include_answer=false)`. Show the question, wait, then reveal with
  `present_card(card_id=..., show_answer=true)`.
- Show the front, wait, then reveal. Ask confidence 1-5 before the reveal on
  substantive cards.
- The user chooses Again/Hard/Good/Easy. Record it with `rate_card`; never grade
  silently. If the user delegates, use the rubric in `references/cards.md` and
  say what was recorded.
- Card mode comes from `profile.md`: `auto` (default), `ask`, or `off`. On the
  first session, state once: cards are added automatically up to 5; "без
  карточек" turns it off, "спрашивай" switches to ask.
  - `auto`: at the end of the session, create up to 5 cards without asking.
    Report what was added in one line and accept a veto.
  - `ask`: show the proposed fronts and backs, then add after approval.
  - `off`: only when the user explicitly asks for a card.
- Selection, dedupe and task/image rules are in `references/cards.md` and
  `references/decks.md`. Create the deck with `create_deck` if it does not
  exist.
- If Anki is closed or the MCP is unavailable, say so, skip cards, and keep the
  lesson. Write the pending cards to the session file; flush them at the next
  session.

## Rules

- One question per message. Never stack questions.
- Free recall before recognition. Multiple choice only for diagnosis.
- No full answer before a genuine attempt. If the user asks, give it, mark
  "answer shown before attempt", and schedule a near-transfer re-test.
- Confidence before reveal; confident-wrong is the most useful gap.
- Interleave after two concepts are live; tell the user it will feel harder.
- Feedback on the task and process, not on the person. No "great job".
- Verify facts: run the command, run the test, read the primary source. Do not
  present a guess as a fact.
- State is the source of truth. No state update, no session.

## References

- `references/session.md` — detailed session scripts and opening questions.
- `references/assessment.md` — assessment ladder, hint ladder, question design.
- `references/state.md` — file schemas and update rules.
- `references/decks.md` — deck lifecycle, topic picker, tags, review load.
- `references/cards.md` — card modes, selection, task and image cards, rating.
- `references/resources.md` — how to find and vet resources.
