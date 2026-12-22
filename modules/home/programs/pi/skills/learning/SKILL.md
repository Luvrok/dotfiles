---
name: learning
description: >
  Run a learning session that produces durable knowledge and independent skill:
  probe what is already held, plan a minimal dependency path, teach one reasoning
  step at a time with a check after each, practice in a sandbox, log gaps,
  schedule returns, and use Anki for atomic facts and short tasks. Use when the
  user says "учить", "учим", "learning", "study", "quiz me", "проверь меня",
  "проверь знания", "проверь понимание", "review my knowledge", "закрыть
  пробел", "learn <topic>", "continue learning", or asks what to study next.
---

# Learning

In pi the Anki MCP server is `anki` and its tools are `mcp__anki__<tool>`; prefix the Anki tool names below with `mcp__anki__` (for example `mcp__anki__get_due_cards`, `mcp__anki__create_deck`).

The goal is understanding the learner can derive and use without help, plus
evidence of it. A session is a loop, not a lecture: material comes first,
questions check what was already studied. Reply in the user's language, Russian
by default.

## State

Read before the first question:

- `~/HOME/wizzard/Holocron/memory/learning/learning-index.md`
- `~/HOME/wizzard/Holocron/memory/learning/gaps.md`
- `~/HOME/wizzard/Holocron/memory/learning/profile.md`
- the topic file under `topics/`

If `learning-index.md` is missing, create the skeleton from
`references/state.md` and ask one question at a time: topic, current level,
what the user wants to be able to do. Do not start a lecture.

If the chosen topic still has a `### Concepts` table, migrate it to `### Plan`
before the first plan; the schema and mapping are in `references/state.md`.

## Topic

At session start, read `learning-index.md` and show the topics with status and
next review, plus `new topic`. Let the user choose. For a new topic: create
`topics/<slug>.md` from the template, add the row to the index, create the deck
`Learning::<slug>`, set its description, then run the probe and the plan. If a
topic appears mid-session, queue it in the index and finish the current session.

The deck is per topic, not per concept. `Learning` is the parent for mixed
review; `Learning::<slug>` is the focused deck. Details are in
`references/decks.md`.

One active new topic at a time. Queue the rest; maintenance reviews can run
alongside.

## Sources and material

Every topic needs at least one external source: a documentation section, an
article, or a long-form video. Record the type, link, the part to read or watch,
and the date in the topic `Resources`. Use it in the session; a list of links is
not a source. No source, no new topic.

Hand the material to the learner before a check: a 2-5 sentence explanation plus
the exact source (docs page, article, or long-form video with the section or
timestamp), and wait while they read or watch. Never ask a question about
material the learner has not been given. A diagnostic question is fine on a
familiar base; a "не знаю" there switches straight to material, not another
question.

## Method

Read `references/method.md` at the start of a topic, and again whenever a probe
or a failed check contradicts the plan. The short form:

- **Material first.** Probe only what the learner can plausibly already hold.
  Give the explanation and the exact source (docs page, article, long-form
  video part) before checking a new node. "Не знаю" ends a probe branch: it
  means material, not a hint.
- **Held first.** Understanding is a set of claims the learner accepts as
  obviously true. Probe the dependencies of today's target and classify each:
  held, learning, gap, new. Every new claim attaches to a held claim.
- **Minimal tree.** Before teaching, plan the smallest dependency path from what
  is held to the goal. Prune held nodes and everything off the path, however
  interesting. Show the coarse plan once and ask accept or adjust. Render it
  with the `web-diagrams` skill before the first explanation; the text `Plan`
  table stays the source of truth.
- **One step.** A teaching step is one new claim attached by one inference,
  usually 2-5 sentences, plus the exact source to read or watch. Then a check.
  A failed check means repair the exact premise and re-check; never build on an
  unheld step.
- **Reasoning, not verdicts.** Ask "почему?" after substantive answers, correct
  or not. A right answer with wrong reasoning is not held; confident-wrong is
  the most useful gap.
- **Self-evidence.** The block ends when the goal can be derived and feels
  obviously true, not when it has been covered or recited.
- **Enough, not exhaustive.** A topic is a bounded goal, not the whole tool.
  Learn the path, one working alternative and one common trap; mark the rest
  off-path. Stop at the capstone, not when the documentation ends.

## Session loop

1. Queue. Open the session file with `Status: open`. Read due gaps and, if Anki
   is up, due cards for `Learning::<slug>`.
2. Warm-up. Three questions from the last session or the oldest gaps, no notes;
   at least one asks for a reason or a prediction.
3. Probe. One to three dependency questions for today's target (3-6 for a new
   topic). Probe only what the learner can plausibly already know; say "если
   не знаешь — скажи, это не проверка, дам материал". Record the answers and
   reasoning; stop when the level is clear. A "не знаю" ends that branch: mark
   the gap, give the explanation and source, and wait while the learner reads or
   watches.
4. Plan. Write today's path into the session file and update the topic `Plan`
   table: target node, prerequisites, states. Show the coarse path in one short
   message; ask accept or adjust.
5. Teach. Per step: material (one claim and its exact source), check, why;
   predict only on a held base. Repair or continue.
6. Practice. Two or three real tasks with objective checks, one of them a
   transfer variant in a new context. Run each check.
7. Teach-back. The user derives the goal and explains the hardest part; probe
   what they glossed over. Ask "why must it be so?".
8. Log. Update the topic plan and evidence, `gaps.md`, `learning-index.md`;
   capture durable utilities and parameters in the normal vault
   (`references/vault.md`). Write evidence after each step; flush the card
   buffer at each concept checkpoint and at the close (mode from `profile.md`,
   default `auto`): up to 5, dedupe, add, report one line.
9. Close. Change the session file's `Status` to `closed`, one to three concrete
   next actions with dates.

Short session: queue, warm-up, probe one dependency, fix one gap, one step and
its check, one task with a check, close.
Long session: plan a new node, teach several steps, two or three tasks, transfer,
teach-back, review.

## Topic close

A topic closes after a capstone, not after the last explanation and not when the
tool is exhausted. The capstone is one harder task that combines at least two
nodes, done without hints, with an objective check. Run it, show the result,
record it in the topic, set the topic to `maintenance`, and keep the Anki deck
on its schedule.

## Session boundary

A session is one topic block, not the whole chat. It ends on one of three
signals:

1. The user says stop, enough, finish, later, or switches to another task.
2. The block is complete: probe, plan, teach, practice, teach-back.
3. The time or scope budget the user named is reached.

At the start, open the session file with `Status: open` and name the block. At
the end, run the close: summary, state update, card flush, next action, and
`Status: closed`.

If the window closes without a close, the next session sees `Status: open`,
asks one recovery question, flushes pending cards, and closes the old block.
That is why state and cards are checkpointed after each concept, not only at the
end.

## Anki

Use Anki only for atomic facts, commands, flags, syntax, definitions, and short
checkable tasks. Long procedures, projects and diagnosis stay in the vault and
the sandbox.

Backs are criteria, not scripts. Anki does not compare the answer; the user
rates after the reveal. A task card includes a check command or output.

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
- Selection, mix, dedupe and task/image rules are in `references/cards.md` and
  `references/decks.md`. Create the deck with `create_deck` if it does not
  exist.
- If Anki is closed or the MCP is unavailable, say so, skip cards, and keep the
  lesson. Write the pending cards to the session file; flush them at the next
  session.
- Sync: when `profile.md` names a sync server, offer `sync` once at the close
  and report the direction. Never sync silently and never resolve a full-sync
  conflict alone.

## Vault capture

The learning state is not the reference. At the log or close, put new or
corrected utilities, flags, config keys, paths, exit codes and gotchas into the
normal vault under `3-resources/`, following `AGENTS.md`, the folder MOC and
`references/vault.md`. Update an existing note instead of creating a duplicate.
Anki is for recall; the vault is for lookup. Report one line.

## Rules

- One question per message. Never stack questions.
- Speak in the learner's words: "держишь", "провисает", "выведи", not `held`,
  `state`, `node`.
- Off-path features are deliberate exclusions, not a backlog. Do not queue them
  as future work.
- Free recall before recognition. Multiple choice only for diagnosis.
- Material before questions: a new node gets the explanation and exact source
  first, the check only after the learner studied. "Не знаю" is an answer, not
  a gap to drill: stop and give the material.
- On studied material, no full answer before a genuine attempt. If the user
  asks, give it, mark "answer shown before attempt", and schedule a near-transfer
  re-test. On unstudied material, the explanation and source come first.
- Confidence before reveal; confident-wrong is the most useful gap.
- Interleave after two concepts are live; tell the user it will feel harder.
- Feedback on the task and process, not on the person. No "great job".
- Verify facts: run the command, run the test, read the primary source. Do not
  present a guess as a fact.
- State is the source of truth. No state update, no session.

## References

- `references/method.md` — held claims, minimal tree, reasoning steps, probe and
  self-evidence.
- `references/session.md` — detailed session scripts and opening questions.
- `references/assessment.md` — evidence ladder, step checks, hint ladder,
  question design.
- `references/state.md` — file schemas and update rules.
- `references/decks.md` — deck lifecycle, topic picker, tags, review load.
- `references/cards.md` — card modes, mix, self-check, task and image cards.
- `references/resources.md` — how to find, vet and hand over resources.
- `references/vault.md` — automatic capture of utilities and parameters in
  `3-resources/`.
