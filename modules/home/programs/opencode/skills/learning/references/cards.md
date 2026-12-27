# Anki cards

Anki is for atomic recall and short checkable tasks, not for the whole lesson.
Tool names are the anki server's own; in pi prefix them with `mcp__anki__`.

## Card mode

Read `profile.md`. Default is `auto`.

- `auto`: create up to 5 cards at the end of the session without asking. This is
  the standing permission recorded in `profile.md`. Report one line with what
  was added. The user can veto and ask to remove a card.
- `ask`: show the proposed fronts and backs, then add after approval.
- `off`: only when the user explicitly asks for a card.

Switch mode when the user says "без карточек", "спрашивай перед карточками",
or "карточки автоматически". Save the mode in `profile.md`. A direct request
("сделай карточку на это") creates the card immediately, regardless of mode.

## What deserves a card

- One fact: a flag, a command form, a syntax rule, a definition.
- One-step relationships: "which unit starts a timer", "what `--prune` removes".
- A common misconception, phrased so the correct answer is unambiguous.
- A decision: a short scenario where the learner chooses the command, the
  option, or the next step.
- A task: one command, unit section, query, or function to write, with an
  objective check.

Do not make cards for multi-step procedures, projects, debugging, or "understand
X". A single command or unit section is a task card, not a procedure.

A card and a vault note can share a fact. The card is the prompt; the note is
the reference. Do not duplicate the whole explanation in both.

## Mix per session

Five cards are a mix, not five definitions.

- At most two definition Q&A.
- At least one task or scenario when the topic is procedural.
- One misconception or prediction.
- The rest: facts, cloze, compare, output.
- Five "why" questions with paragraph answers are a failed mix.

## Self-check, not exact wording

Anki does not compare the answer with the back. It shows the back and asks the
learner to rate. The back is a criterion, not a text to match.

- Task: reference command and a check command or output.
- Scenario: decision, one line why, and the criterion.
- Prediction: mechanism in one line.
- Misconception: correct claim and what actually happens.
- Fact: one line.

If the back needs a paragraph, split the card or move the explanation to the
topic file. A card whose answer must be memorized word for word is a bad card.

## Auto selection

Keep a card buffer during the session. At the end, select from it in this order:

1. Corrected gaps: a misconception or scenario card, one per atomic gap.
2. One task or scenario from the session's independent task, or from a real
   decision the learner will face.
3. One prediction or output-interpretation card.
4. Key facts or commands that were missed or needed a hint: up to two.
5. One image card if the session used a visual and the question depends on it.

Stop at five. If the mix is five definitions, replace two with a task or
scenario and a prediction or misconception before adding. If there are no good
candidates, add zero and say so. Do not card things the user recalled easily,
one-off context, or a whole project.

## Card forms

- Free recall: front is a short question, back is the answer.
- Cloze: one deletion per card, enough context to make the answer unique.
- Reversed cards only when both directions are genuinely useful.
- No multiple choice. Recognition is weaker than recall.
- No "list all flags" cards. Split them or use a real task.

Task, scenario, prediction, misconception, and output cards use the same Basic
model: prompt on the front, short answer plus criterion on the back.

## Quality

- One claim or one decision per card.
- The learner's own words, not a copied AI summary.
- Enough context to be unambiguous, no extra story.
- Back is at most two short sentences plus a one-line criterion. The
  explanation stays in the topic file.
- The answer should be checkable in a few seconds.
- If the card needs a paragraph to explain, it is not a card yet.
- A deck is for the goal, not the tool's manual. Do not card every flag; card
  what the goal needs and one common trap. Off-path features stay off the deck.

## Deck and tags

- Deck: `Learning::<slug>`, for example `Learning::restic-systemd`.
- Tags: `topic::<slug>`,
  `kind::fact|task|scenario|prediction|misconception|image`,
  `domain::shell|code|sql|config|concept`, `source::<short>`, `gap::<id>`.
- Keep the deck dedicated. Do not mix with existing language or exam decks.

## Dedupe

Before adding, call `find_notes` with a distinctive phrase from the front, the
deck, or the tag. If a near-duplicate exists, update it instead of adding a new
one. Never add a card that repeats an existing card with different wording.

## Limits

Up to 5 new cards per session; aim 3-5 when the material supports it, zero when
no candidate is good. If the due backlog across `Learning` is above about 100
cards, add 0-2 and say why. If the user wants more, queue
them in the session log and add them later. A large card dump makes the review
queue unmanageable and hides the real gaps.

## Checkpoint flush

After each concept or independent task, flush the buffer if it has one to three
cards. In `auto` mode this is silent except for a one-line report. The session
close is the final flush, not the only write. If the window closes, only the
current buffer is at risk, not the whole session.

## Anki MCP flow

The addon exposes a local HTTP MCP. Check the tool schema for exact fields.

1. `list_decks`; if `Learning::<slug>` is missing, call
   `create_deck(deck_name="Learning::<slug>")`.
2. `get_due_cards(deck_name="Learning::<slug>", include_answer=false)`.
3. Show the `question`. Wait for the answer.
4. Ask confidence 1-5 before the reveal on substantive cards.
5. `present_card(card_id=<id>, show_answer=true)`.
6. The user chooses Again/Hard/Good/Easy. Record with
   `rate_card(card_id=<id>, rating=1..4)`: 1 Again, 2 Hard, 3 Good, 4 Easy.
7. At the end, flush the buffer:
   - `auto`: show one line with the fronts, dedupe, add, report. Do not wait for
     approval.
   - `ask`: show the fronts and backs, then add after approval.
   - `off`: do not add unless asked.
8. `find_notes(query='deck:"Learning::<slug>" "<distinctive phrase>"')` for
   duplicates, then `add_note(deck_name="Learning::<slug>", model_name="Basic",
   fields={"Front": "...", "Back": "..."}, tags=[...])` unless the deck uses
   another model.

If Anki is closed or the MCP is unavailable: say so, skip the card queue, write
the proposed cards to the session file with status `pending`, and continue the
lesson. At the next session, flush pending cards before adding new ones.

## Task cards

A task card is a short prompt plus a model answer and a check. The learner writes
in a real terminal or editor; the back is a reference and a check, not a text to
match. Task cards are slower on review, so one per session is enough.

Front:

```
Write the [Timer] section for a user timer that runs restic backup daily at
03:00 and catches up after downtime.
```

Back:

```ini
[Timer]
OnCalendar=*-*-* 03:00:00
Persistent=true
```

Check: `systemd-analyze calendar '*-*-* 03:00:00'`.

One command, one unit section, one function, one query. A project is not a card.
Use tags `kind::task` and `domain::shell|code|sql|config`.

## Image cards

Use an image only when the question depends on it: topology, command output,
before/after, filesystem layout.

- Prefer official documentation images, Wikimedia images with a clear license,
  or a screenshot of the learner's own terminal.
- Store with `store_media_file(filename="<name>.png", url=... )` or `path=...`,
  then use the returned `filename` in `<img src="...">`.
- 1-2 image cards per session, small files, source and license recorded.
- Use tags `kind::image` and `source::<short>`.

## Veto and cleanup

In `auto` mode the user can still veto:

- "Убери последнюю" or "эта лишняя": find the note, confirm, then delete it.
- "Перепиши": update the note fields instead of adding a duplicate.
- "Не надо карточек сегодня": set the session mode to `off`; do not change the
  profile unless the user says so.

## Rating rubric

The user rates. If the user explicitly delegates:

- Again: wrong, or needed the full answer.
- Hard: correct after a hint or a long struggle.
- Good: correct with normal effort.
- Easy: instant and fully correct.

Say which rating was recorded. Never rate a card silently; the FSRS schedule is
only useful if the grade reflects the user's recall.
