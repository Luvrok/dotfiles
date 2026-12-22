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
  sessions/YYYY-MM-DD[-slug].md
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

Topic status: `new`, `queued`, `learning`, `maintenance`. `maintenance` means the
path is held, the capstone passed, and Anki continues.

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

The goal, the minimal tree and the evidence for one topic. A project roadmap,
when one exists, sets the scope; the `Plan` tree is the teaching order inside
that scope, not a second roadmap. New files start from
`topics/_template.md`; replace `{{date:YYYY-MM-DD}}` with the current date.

```markdown
## restic + systemd timer

> Goal and scope in one line.

### Goal

- Derive: why `forget` removes snapshots but not data, and why `prune` removes
  only data no remaining snapshot references.
- Do: configure a policy that keeps what is needed, and prove a restore.

### Objectives

- [ ] objective at apply level

### Plan

| Node | Depends on | State | Level | Evidence | Next review |
|---|---|---|---|---|---|
| repository and snapshot |  | held | explain | 2026-12-07 lab: init, backup, snapshots `16219195`, teach-back | 2026-12-08 |
| backup and exclude | repository and snapshot | learning | apply | 2026-12-07, `--exclude '*.log'`, 2 files | 2026-12-10 |
| retention policy | repository and snapshot | gap |  | re-test failed, confuses parent and snapshot | 2026-12-10 |
| systemd units |  | held | apply | 2026-11, wrote user units and timers | 2026-12-10 |
| systemd timer | systemd units | new |  |  |  |
| failure handling | systemd timer | off-path |  | later, after the timer works |  |

### Practice

- The real tasks, two or three per session.

### Capstone

- Task: one harder task that combines at least two nodes.
- Check: command, test, file state, or rubric.
- Result: what was shown, date.

### Resources

| Source | Type | Part | Checked |
|---|---|---|---|
| [restic docs](https://restic.readthedocs.io/en/stable/060_forget.html) | docs | Removing backup data | 2026-12-10 |

### Anki

- Deck: `Learning::<slug>`
- Note type: Basic
- Card mode: from [[profile]]

### Related

- [[learning-index]]
- [[gaps]]
```

States:

- `held`: reconstructed without help, at least explain level.
- `learning`: correct with a hint, a guess, or incomplete reasoning.
- `gap`: wrong or missing; a specific gap row exists or is created.
- `new`: on the path, not probed yet.
- `off-path`: not needed for the current goal; keep the row, do not delete it.
  It is a deliberate exclusion, not a backlog.

Levels: `recall`, `explain`, `apply`, `transfer`, `retained`.

Diagram: `9-files/learning/<slug>-tree.png`, linked from `### Related`.

Old topic files may still have a `### Concepts` table without `Depends on`.
When the topic next opens, migrate it: rename the section to `Plan`, add
`Depends on`, rename `Status` to `State`, map `mastered` to `held`, `decayed` to
`gap`, keep the rest. Old `### Resources` bullet lists remain valid; convert
them to the table with links when the topic next opens, and add the link to a
row that has none. Do the migration lazily, not in bulk.

## sessions/YYYY-MM-DD.md

Append-only log for the day. One file per block; `<slug>` names the topic when
several blocks run on the same day. Existing files keep their names.

```markdown
## Session 2026-12-10 14:10

> Topic, length, energy if relevant.

Status: open

### Focus

- Target node and why.

### Probe

| Dependency | Question | Answer | State |
|---|---|---|---|
| snapshot vs repository | what does a snapshot point to? | described a copy, not a reference | gap |

### Plan

- held A -> gap B -> target C; repair B first.

### Checkpoints

- 14:25 step C1 check passed, reasoning quoted; cards flushed.

### Evidence

- What the user did without help, reasoning quotes, hints needed.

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

Older session logs keep their shape; use the new sections from the next block.
At the close, change the block's top `Status: open` to `Status: closed`. A
session file can hold several blocks. Each block has its own heading and
`Status`. The last block stays `open` if the user disappeared; the next session
uses it for recovery.

## Update rules

- Read state before the first question; write it before the session ends.
- Every topic has at least one external source in `Resources`; the Source cell
  holds the markdown link and Part says the section, page or timestamp. A link
  list is not a source.
- Practice has two or three tasks per session; at least one is executed and
  checked. A topic closes only after the capstone passes.
- Open each block with `Status: open`; change that line to `Status: closed` at
  the close.
- Probe before the plan; write the plan before the first explanation.
- Checkpoint after each concept: evidence, topic states, card flush. The session
  close is the final flush, not the only write.
- Append evidence; do not rewrite history. Correct a wrong row, keep the date.
- One gap per row. Split a vague gap into two specific ones.
- Do not add `off-path` nodes to Objectives. They are deliberate exclusions,
  not pending work.
- State transitions:
  - `new` to `held` when a probe shows unaided reconstruction.
  - `new` to `learning` after supported success.
  - `gap` to `learning` after a successful repair and a new surface.
  - `learning` to `held` after unaided derivation or application.
  - `held` to `gap` after a failed delayed review, with the date.
  - `off-path` stays in the table; it can return when the goal changes.
- Re-plan when a probe or a failed check contradicts the tree. Do not protect
  the old plan.
- Do not mark a node `held` from one correct answer. A single probe answer is a
  candidate; use varied evidence and a delayed re-test.
- A topic closes after the capstone passes, not after the last explanation and
  not when the tool is exhausted. Record the result, set the topic to
  `maintenance`, and keep the Anki deck.
- Do not delete a deck when the topic closes. Anki continues after the topic.
- If a card and a gap describe the same thing, keep the gap for the skill and
  the card for the atomic fact. Do not duplicate the whole explanation.
- When a vault note is created or updated, link it in the topic `### Related`
  and report one line.
- Pending cards flush at the start of the next session before new cards.
- Card mode lives in `profile.md`; a session override does not rewrite the
  profile unless the user says so.
- Weekly: read `gaps.md`, close what is done, re-test what is due, update
  `learning-index.md`, re-plan stale trees.
- If the state grows past a screen, archive closed gaps to the topic file and
  keep only open and re-test rows.
