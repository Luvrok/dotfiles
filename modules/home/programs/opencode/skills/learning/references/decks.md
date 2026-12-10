# Decks

One deck per topic, not per concept. The deck lives as long as the topic is
being learned or maintained.

## Tree

```
Learning
  Learning::restic-systemd
  Learning::nginx-locations
  Learning::python-argparse
```

- `Learning` is the parent. Study it for interleaved review across topics.
- `Learning::<slug>` is the focused deck for one topic.
- Do not create `Learning::restic-systemd::snapshots` for every concept. Use
  tags and cards inside the topic deck.
- The slug matches the topic file: `topics/restic-systemd.md` gets
  `Learning::restic-systemd`.

## Topic picker

At session start, read `learning-index.md` and show:

- existing topics with status and next review;
- `new topic`.

For a new topic:

1. Ask for the name, the goal, and the current level.
2. Make a kebab-case slug.
3. Copy `topics/_template.md` to `topics/<slug>.md` and fill the title and goal.
4. Add the row to `learning-index.md` with the deck name and status `new`.
5. Call `list_decks`; if `Learning::<slug>` is missing, call
   `create_deck(deck_name="Learning::<slug>")`.
6. Set the deck description with
   `update_deck_description(deck_name="Learning::<slug>", description=...)`.
7. Run the calibration interview from `references/session.md`.

If a topic appears mid-session, add it to the index with status `queued` and
finish the current session. Switch only when the user insists.

## Deck description

Keep the purpose and the vault link in the deck itself:

```
Goal: restic backups with a systemd timer and a proven restore.
Vault: memory/learning/topics/restic-systemd.md
Cards: facts, shell tasks, output screenshots.
```

The parent `Learning` deck:

```
All learning topics. Study this deck for interleaved review; subdecks for focused study.
```

## Note type

Start with `Basic` and tags. Fields are `Front` and `Back`; the back holds the
answer, the check, and the source. This is enough for facts, tasks and images.

A custom `Learning` note type with `Prompt`, `Answer`, `Check`, `Source` is a
later upgrade if the deck grows and the back becomes crowded. Do not create it
on the first session.

## Tags

- `topic::<slug>`: the topic.
- `kind::fact`: one atomic fact, command, flag, syntax rule.
- `kind::task`: a short task the learner writes by hand.
- `kind::scenario`: a situation and a decision, not a definition.
- `kind::prediction`: what happens next and why.
- `kind::misconception`: a tempting wrong claim and the correction.
- `kind::image`: the question depends on an image.
- `domain::shell|code|sql|config|concept`: the answer format.
- `source::<short>`: the primary source.
- `gap::<id>`: the card came from a logged gap.

Tags are how the deck stays filterable without splitting it into tiny decks.

## Review load

- At session start, review due cards for the selected deck for 5-10 minutes,
  maximum about 20 cards. Then move to the lesson.
- Study the parent `Learning` deck when the goal is interleaved review.
- If the due backlog across `Learning` is above about 100 cards, add 0-2 new
  cards this session and say why.
- Default new-card budget: 3-5 per session, hard maximum 5.
- A new card is not a reward for finishing. It is a scheduled return.

## Living deck

- Cards are added after evidence, not before.
- Every session ends with a flush: add, skip, or queue pending cards.
- Weekly: find leeches and duplicates, rewrite or suspend bad cards, check that
  the deck description still matches the goal.
- When a topic is finished, keep the deck for maintenance. Mark the topic
  `maintenance` in `learning-index.md`; do not delete the deck.
- A card that is wrong or ambiguous is worse than no card. Rewrite it or
  suspend it.

## Task cards

A task card is a prompt plus a model answer and a check. The learner writes in a
real terminal or editor, not inside Anki.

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

Keep the task small: one command, one unit section, one function, one query. A
project is not a card.

## Image cards

Use an image when the question is visual: topology, output, before/after,
filesystem layout.

- Prefer official documentation images, Wikimedia images with a clear license,
  or a screenshot of the learner's own terminal.
- A web image is allowed when it has a clear source and license. Do not use a
  random search result.
- Store with `store_media_file` using a URL or a local path, then put the
  returned filename in `<img src="...">` in the front or back.
- 1-2 image cards per session. Keep the file small.
- Record the source and license in the back or in a `source::` tag.
- Do not use random search images as decoration.
