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

| Topic | File | Status | Next | Last session |
|---|---|---|---|---|
| restic + systemd | [[restic-systemd]] | learning | 2026-12-10 | 2026-12-07 |

### Queue

- Gaps: [[gaps]]
- Profile: [[profile]]
```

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

### Related

- [[learning-index]]
- [[gaps]]
```

Levels: `recall`, `explain`, `apply`, `transfer`, `retained`. Status: `new`,
`learning`, `mastered`, `decayed`.

## sessions/YYYY-MM-DD.md

Append-only log for the day. Multiple sessions can share one file.

```markdown
## Session 2026-12-07

> Topic, length, energy if relevant.

### Focus

- What was attempted.

### Evidence

- What the user did without help, what needed hints.

### Gaps

- New gap ids or existing ids.

### Cards

- Proposed or added cards, with deck and tags.

### Next

- One to three concrete actions with dates.
```

## Update rules

- Read state before the first question; write it before the session ends.
- Append evidence; do not rewrite history. Correct a wrong row, keep the date.
- One gap per row. Split a vague gap into two specific ones.
- Do not mark `mastered` from one correct answer. Use varied evidence and a
  delayed re-test.
- If a card and a gap describe the same thing, keep the gap for the skill and
  the card for the atomic fact. Do not duplicate the whole explanation.
- Weekly: read `gaps.md`, close what is done, re-test what is due, update
  `learning-index.md`.
- If the state grows past a screen, archive closed gaps to the topic file and
  keep only open and re-test rows.
