# Anki cards

Anki is for atomic recall, not for the whole lesson.

## What deserves a card

- One fact: a flag, a command form, a syntax rule, a definition.
- One-step relationships: "which unit starts a timer", "what `--prune` removes".
- A common misconception, phrased so the correct answer is unambiguous.

Do not make cards for multi-step procedures, projects, debugging, or "understand
X". Those live in the topic file and the sandbox.

## Card forms

- Free recall: front is a short question, back is the answer.
- Cloze: one deletion per card, enough context to make the answer unique.
- Reversed cards only when both directions are genuinely useful.
- No multiple choice. Recognition is weaker than recall.
- No "list all flags" cards. Split them or use a real task.

## Quality

- One fact per card.
- The learner's own words, not a copied AI summary.
- Enough context to be unambiguous, no extra story.
- The answer should be checkable in a few seconds.
- If the card needs a paragraph to explain, it is not a card yet.

## Deck and tags

- Deck: `Learning::<topic-slug>`, for example `Learning::restic-systemd`.
- Tags: `topic::<slug>`, `source::<short>`, `gap::<id>` when relevant.
- Keep the deck dedicated. Do not mix with existing language or exam decks.

## Dedupe

Before adding, call `find_notes` with a distinctive phrase from the front, the
deck, or the tag. If a near-duplicate exists, update it instead of adding a new
one. Never add a card that repeats an existing card with different wording.

## Limits

3-5 new cards per session. If the user wants more, queue them in the session
log and add them in a later session. A large card dump makes the review queue
unmanageable and hides the real gaps.

## Anki MCP flow

The addon exposes a local HTTP MCP. Check the tool schema for exact fields.

1. `list_decks` and `create_deck` if `Learning::<topic>` is missing.
2. `get_due_cards` with the deck filter, answer hidden.
3. Show the front. Wait for the answer.
4. Ask confidence 1-5 before the reveal on substantive cards.
5. Reveal with `present_card` or `get_due_cards` with answers included.
6. The user chooses Again/Hard/Good/Easy. Record with `rate_card`.
7. At the end, propose 3-5 cards. Show front and back. Get approval.
8. `find_notes` for duplicates, then `add_note` with the deck, Basic note type
   unless the deck uses another model, fields, and tags.

If Anki is closed or the MCP is unavailable: say so, skip the card queue, write
the proposed cards to the session file, and continue the lesson.

## Rating rubric

The user rates. If the user explicitly delegates:

- Again: wrong, or needed the full answer.
- Hard: correct after a hint or a long struggle.
- Good: correct with normal effort.
- Easy: instant and fully correct.

Say which rating was recorded. Never rate a card silently; the FSRS schedule is
only useful if the grade reflects the user's recall.
