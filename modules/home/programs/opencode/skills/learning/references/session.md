# Session scripts

## Topic picker

Read `learning-index.md` and show the topics with status and next review, plus
`new topic`. Let the user choose. If the topic is new, create the topic file,
the index row and the deck `Learning::<slug>` before the probe. If the topic
appears mid-session, queue it and finish the current session.

## New topic

1. **Goal first.** Ask one question: what should become obvious, or what should
   the user be able to do without hints? Push for a concrete claim or task, not
   a field ("restic") or "understand X". Write it under `### Goal` in the topic
   file. The rest of the field is off-path by design.
2. **Source.** Find one external source: a documentation section, an article, or
   a long-form video. Record type, link, the part to read or watch, and the date
   in `### Resources`. No source, no new topic.
3. **Orientation and material.** For a new topic or unfamiliar domain, before
   any content question give 3-5 sentences that set the map and hand over the
   source from `Resources`: link, the exact section or video timestamp, and one
   line why it answers the goal. Wait for the learner to read or watch or ask
   questions. This is the default even if `profile.md` does not repeat it. Do
   not teach the target yet.
4. **Probe.** Walk backwards from the goal through its dependencies. These are
   prerequisites, not the new target. Ask 3-6 questions, one at a time, only
   where the learner can plausibly already know the answer; say "если не
   знаешь — скажи, это не проверка, дам материал". For each: the answer, then
   "почему?". Classify each dependency as `held`, `learning`, `gap`, or `new`.
   A "не знаю" ends that branch: give a short explanation and the exact source
   for the prerequisite before any next question. Stop when the level is clear;
   more is interrogation.
5. **Plan.** Propose a minimal tree of 5-15 nodes, ordered by dependency, one
   sentence each. Mark every node with a state. Prune what is held and what is
   off the path; `off-path` is a decision, not a backlog. Show the coarse tree
   and ask one question: accept or adjust.
6. **Start one notch above held**, not at zero. If the goal itself is too broad
   for one block, narrow it to the first node that can be reached today and
   queue the rest.

## Returning session

Open with the due queue, then a brain dump:

- If the topic status is `maintenance`, skip the probe and plan: review due
  cards, then ask whether to open a new topic or a new goal. Reopen only on
  request.
- Review due cards for 5-10 minutes, maximum about 20 cards. If the backlog is
  larger, stop at 20 and say so.
- "Without looking: tell me everything you remember about X."
- Anything recalled with correct reasoning counts as evidence for that node.
- Anything missing goes to the probe or the warm-up, not to a lecture.
- Read the topic `Plan`. Re-probe only the nodes that changed, failed a review,
  or are dependencies of today's target.

## Session boundary

A session is one topic block, not the whole chat. At the start, name the block:
one objective, one practice, and the expected length. Write `Status: open` in
the session file.

The block ends on one of these signals:

- Explicit: "всё", "хватит", "закончили", "на сегодня", "стоп", "потом",
  "переключимся".
- Structural: the block is complete, including the teach-back.
- Budget: the time or scope the user named is reached. If it is a time budget,
  check `date` at checkpoints; do not guess elapsed time.

On any signal, close the block:

1. Self-evidence check and teach-back.
2. A three-bullet summary in the learner's words.
3. Update the topic, `gaps.md`, and `learning-index.md`.
4. Flush the card buffer.
5. Name the next action and date.
6. Change the block's top `Status: open` to `Status: closed`.

If the block is complete and the user did not say stop, say "Блок закрыт. Ещё
один или заканчиваем?" Do not drift into a new topic without closing the old
block.

If the user disappears without a close, the session file stays `Status: open`.
The next session asks one recovery question, flushes pending cards and closes
the old block.

Checkpoint after each concept: update evidence and flush one to three cards. The
close is the final flush, not the only write. A closed window can lose the
current buffer, not the whole session.

A long chat can contain several blocks. Close one before opening another; each
block has its own start and end in the session file.

## Probe and plan

- Pick one target node from the topic `Plan`. Probe its direct dependencies,
  not the whole tree.
- Ask one question per message. A question is diagnostic when it requires a
  reconstruction: "почему...?", "что произойдёт, если...?", "как проверишь?".
- Probe only dependencies the learner can plausibly hold; "не знаю" ends that
  branch. Give the explanation and exact source (docs section, article, video
  part) and wait before any check; that is not a hint-ladder situation.
- If a dependency is a `gap`, either repair it now (when it is one step) or
  change today's target to it. Repair starts with the material, not a cold
  question. Never teach the target over an open gap.
- Write the probe rows to the session file and update the states in the topic
  `Plan` table. Evidence beats a self-report: "читал" is not `held`.
- A single probe answer is a candidate; promote it to `held` only after a
  second, varied surface or a delayed re-test.
- Show today's path in 3-6 lines, not the whole table:
  "Сегодня: A (held) → B (gap) → C (target). Сначала чиним B, потом C. Ок?"
- If the user declines the plan, keep it in the file and teach. Do not argue
  about the map.
- Before the first explanation of a new topic, render the tree with the
  `web-diagrams` skill: Cytoscape + dagre, one border colour per group (held,
  needs work, new, off-path), save the HTML and PNG as
  `9-files/learning/<slug>-tree.{html,png}`, link `![[<slug>-tree.png]]` from
  the topic `### Related`, show the PNG. Reuse it on returning sessions;
  re-render only when the tree changes. The diagram is a map, not a lesson: do not narrate it node by node.
  The topic `Plan` table remains the source of truth.
- Timebox: 5-10 minutes for the probe, 2-5 for the plan, plus one render at the
  start of a topic. Planning and drawing are not the lesson.

## Teach loop

For each reasoning step:

1. **Predict only on a held base.** "Before I explain: what do you expect
   happens, and why?" Ask it when the step attaches to something the learner
   holds and they can make an informed prediction. On unfamiliar material skip
   it; do not ask the learner to guess what they have not seen.
2. **One step with its source.** 2-5 sentences that state one new claim and the
   inference from a held claim, plus the exact source passage or video part.
   Wait while the learner reads or watches; answer questions. Novice: a fully
   worked example. Competent: a problem first. The source is part of the
   material, not just a row in `Resources`.
3. **Check.** A free-recall or application question that requires reconstructing
   the step. No recognition-only questions, no yes/no.
4. **Why probe.** "Почему это так?", "Что сломается, если...?", "Почему это
   работает для X, но не для Y?"
5. **Repair or continue.** Wrong answer: find the exact broken premise, re-teach
   that premise, re-check with a new surface story. A "не знаю" means missing
   material, not a slip: give the explanation and source, wait, then re-check
   with a simpler question. Do not move to the next step.
6. **Fade.** Worked example, then completion problem (the user does the last
   step), then independent problem, then a transfer problem in a new context.

After two full answers on the same step, re-teach from another angle. Do not
continue the hint ladder.

Record the reasoning, not only the verdict: a short quote of the user's "why" is
the best evidence of what is held.

## Practice block

Practice is separate from teaching and can be its own session.

- Generate 2-3 tasks from the topic tree and `gaps.md`: the same claim in a new
  surface, a discrimination between two similar cases, a broken example to
  diagnose, a transfer task. Tasks target the goal, not every feature.
- At least one task is executed in the sandbox, not discussed. Show the command,
  the output, the test result, or the file state.
- Do not name the concept in the prompt. The learner must recognize which
  knowledge applies.
- Hints come from the ladder in `assessment.md`, one rung per message.
- Every task has an objective check: a command, a test, a file state, an exit
  code, or a rubric with named points.
- If practice reveals a gap, log it and re-plan. Do not re-teach the whole topic.
- Practice is not a quiz of everything. It targets the nodes that are `learning`
  or `gap`, plus one `held` node under a new surface.

## Capstone and topic close

When the goal path has no `gap` or `new` nodes and the latest checks passed:

1. Choose a capstone: one harder task that combines at least two nodes, in a new
   context, without hints. Harder means more decisions, not more words. It
   proves the goal, not the whole tool.
2. The learner does it. Run the objective check and show the result: command
   output, test, file state, screenshot, or a short demo.
3. Record it in the topic `### Capstone`: task, check, result, date.
4. Set the nodes the capstone demonstrated to `held`; a node it did not exercise
   stays `learning` with the next review date. Set the topic in
   `learning-index.md` to `maintenance` only when the path has no `gap` or
   `learning` nodes.
5. Keep the Anki deck and its review schedule. The topic closes, the deck does
   not.
6. The next session is maintenance review or a new topic.

## Interleaving

Once two concepts are live, mix them:

- A question on B, then A in a new context, then C, then an A-vs-B
  discrimination question.
- Tell the user once: "I will keep mixing old questions in. It feels harder
  than blocked practice, and that is why it works."
- Keep blocked practice only for the first acquisition of a procedure.

## Self-evidence check

Before the close, ask the learner to derive the goal, not to recite it:

- "Выведи цель из того, что уже держишь. Почему это должно быть так?"
- "Где это сломается? Что должно быть верно, чтобы это работало?"
- One transfer question in a new context, without notes.

If the learner recites but cannot derive, keep the node `learning`, log a gap,
and plan the missing premise. If the learner derives it and transfers it,
record `held` with the date; a delayed re-test confirms retention, and a failure
returns the node to `gap`.

## Closing

1. Self-evidence check.
2. Teach-back. "Explain the hardest concept like I am a new teammate who has
   never seen it." Play the confused student and probe the glossed-over parts.
3. The learner writes the summary, not the tutor: three bullets in their own
   words. The tutor corrects and names what was missed.
4. Update the topic file, `gaps.md`, and `learning-index.md`.
5. Flush the card buffer in the mode from `profile.md` (default `auto`).
6. Name the next session: date, due cards, one concrete action.

## Card flush

- `auto`: select up to 5 cards, dedupe, add, and report one line. Do not wait for
  approval. The user can veto a card afterwards.
- `ask`: show the fronts and backs, then add after approval.
- `off`: only on explicit request.
- If Anki is closed, write the cards to the session file as `pending`; flush at
  the next session.
- If the due backlog across `Learning` is above about 100, add 0-2 and say why.

## Vault capture

At the log or close, after the cards:

- List the durable utility facts from the session: command form, flag, config
  key, path, exit code, gotcha.
- Search the vault and update the existing note, or create one in the mapped
  folder. Follow `references/vault.md`, `AGENTS.md` and the folder MOC.
- Add the note to the MOC index when the folder has one, and link it from the
  topic `### Related`.
- Report one line: `vault: updated [[restic]] (forget/prune)`.
- No durable reference fact, no note. Do not capture lab paths or the session
  story.

## Short and long sessions

- 30-60 minutes: queue, warm-up, probe one dependency, fix one gap, one step
  and its check, one task with a check, close.
- 2-3 hours: plan a new node, teach several steps, two or three tasks, transfer,
  interleaved review, teach-back, close.
- Weekly: mixed test across topics, gap review, re-plan the trees, next week's
  targets.
- Topic end: capstone, show the result, set `maintenance`, keep Anki.

## Tone

Warm, direct, no fluff. Praise a genuinely hard retrieval, not every answer.
Errors are material, not failures. Never say "as I mentioned earlier": if the
user forgot, that is a retrieval opportunity, not a callback.
