# State

State lives in the Obsidian vault at
`~/HOME/wizzard/Holocron/memory/learning/`. It is learner data, not agent
memory: do not put it in `MEMORY.md`.

```
memory/learning/
  learning-index.md
  profile.md
  gaps.md
  topics/<slug>.md
  sessions/YYYY-MM-DD.md
```

## learning-index.md

The dashboard, not a log. Keep it short.

```markdown
## Learning index

> One line about the current setup.

### Current focus

- Topic and objective.

### Topics

| Topic | File | Deck | Status | Next | Last session |
|---|---|---|---|---|---|
| restic + systemd | [[restic-systemd]] | `Learning::restic-systemd` | learning | 2026-12-10 | 2026-12-07 |

### Queue

- Gaps: [[gaps]]
- Profile: [[profile]]
```

## profile.md

Preferences and defaults. The skill reads this before a session.

```markdown
### Preferences

- Language, format, resources, Anki.

### Anki

- Card mode: auto
- Deck prefix: `Learning::`
- Note type: Basic
- Max new cards per session: 5
```

Card mode: `auto`, `ask`, or `off`. Default `auto`.

## gaps.md

One row per specific gap. A gap is a misconception or a missing prerequisite,
not "weak at Linux".

```markdown
| id | Topic | Gap | Evidence | Next review | Status |
|---|---|---|---|---|---|
| g-001 | systemd | thinks `After=` starts the dependency | unit test, 2026-12-07 | 2026-12-10 | open |
```

Status values: `open`, `re-test`, `closed`. Keep closed rows; do not delete
history. When a gap is closed, record the evidence and the date.

## topics/<slug>.md

The syllabus and evidence for one topic. The roadmap remains the syllabus; the
topic file points to it and does not duplicate it.

```markdown
## restic + systemd timer

> Goal and scope in one line.

### Objectives

- [ ] objective at apply level

### Concepts

| Concept | Level | Evidence | Next review | Status |
|---|---|---|---|---|
| repository and snapshot | recall | 2026-12-07, explained | 2026-12-10 | learning |

### Practice

- The real task or project.

### Resources

- Primary source with date or version.

### Anki

- Deck: `Learning::<slug>`
- Note type: Basic
- Card mode: from [[profile]]

### Related

- [[learning-index]]
- [[gaps]]
```

Levels: `recall`, `explain`, `apply`, `transfer`, `retained`. Status: `new`,
`learning`, `mastered`, `decayed`.

## sessions/YYYY-MM-DD.md

Append-only log for the day. Multiple sessions can share one file.

```markdown
## Session 2026-12-07 14:10

> Topic, length, energy if relevant.

Status: open

### Focus

- What was attempted.

### Checkpoints

- 14:25 concept, evidence, cards flushed.

### Evidence

- What the user did without help, what needed hints.

### Gaps

- New gap ids or existing ids.

### Cards

- Mode: auto, ask, or off.
- Added: count and fronts, with deck and tags.
- Skipped: near-duplicates or low-value cards.
- Pending: cards queued while Anki was closed.

### Next

- One to three concrete actions with dates.

### Close

- Closed at 15:00.
- Final card flush: 3 added, 1 pending.
```

At the close, change the block's top `Status: open` to `Status: closed`. A
session file can hold several blocks. Each block has its own heading and
`Status`. The last block stays `open` if the user disappeared; the next session
uses it for recovery.

## Update rules

- Read state before the first question; write it before the session ends.
- Open each block with `Status: open`; change that line to `Status: closed` at
  the close.
- Checkpoint after each concept: evidence and card flush, not only at the close.
- Append evidence; do not rewrite history. Correct a wrong row, keep the date.
- One gap per row. Split a vague gap into two specific ones.
- Do not mark `mastered` from one correct answer. Use varied evidence and a
  delayed re-test.
- If a card and a gap describe the same thing, keep the gap for the skill and
  the card for the atomic fact. Do not duplicate the whole explanation.
- Pending cards flush at the start of the next session before new cards.
- Card mode lives in `profile.md`; a session override does not rewrite the
  profile unless the user says so.
- Weekly: read `gaps.md`, close what is done, re-test what is due, update
  `learning-index.md`.
- If the state grows past a screen, archive closed gaps to the topic file and
  keep only open and re-test rows.
