# Vault capture

The learning state is not the reference. A session that produces a utility,
command, flag, config key, path, exit code, or gotcha also feeds the normal
vault under `3-resources/`. Anki handles atomic recall; the vault handles lookup
and context.

## When

Capture automatically at the log or close, without asking, when at least one of
these is true:

- a command, flag, config key, path, or exit code was new or corrected;
- the learner needed a hint or made a confident-wrong mistake on it;
- the session source explains it and the note is missing it.

Do not capture one-off lab paths, session narrative, or facts already in the
note. No durable reference fact, no note.

A session override: "не надо заметок" or "не пиши в vault" skips capture for
this session. It does not change the default.

## Where

| Content | Folder |
|---|---|
| Linux command or utility | `3-resources/linux/utils/<tool>.md` |
| Linux concept | `3-resources/linux/concepts/<concept>.md` |
| Linux service | `3-resources/linux/services/<service>.md` |
| Local procedure | `3-resources/linux/guides/<guide>.md` |
| Bug or symptom | `3-resources/linux/issues/<issue>.md` |
| Git | `3-resources/git/` |
| Nix | `3-resources/nix/` |
| Network | `3-resources/networking/` |
| Security tool | `3-resources/security/tools/` |
| Python, Go, database | `3-resources/coding/...` |
| Unclear | `0-inbox/`, and say so |

The mapping above is the user's explicit instruction and overrides the
`AGENTS.md` default that unsorted notes go to `0-inbox`.

Follow `AGENTS.md` and the folder MOC. For Linux read
`3-resources/linux/linux-moc.md` and use `8-templates/utility.md`. The utility
skeleton is `## <tool>`, lead, `### Syntax`, `### Options`, `### Examples`,
`### Config`, `### Notes`, `### Related`; remove empty sections.

## Procedure

1. Search the vault: filename, title, aliases, `grep` for the command. If a note
   exists, update it. Never create a duplicate.
2. Read the existing note and the folder MOC. For a new note, copy the skeleton,
   replace `{{date:YYYY-MM-DD}}` and `{{title}}`, and fill only the sections the
   material supports.
3. Add the durable fact: command form, option, config path, default, exit code,
   gotcha. Keep the note's style; put the source link and the date checked in
   the lead or `### Notes`.
4. Add wikilinks: the learning topic, adjacent notes, the MOC.
5. Update the MOC index when the folder has one (`linux-moc.md`,
   `security-moc.md`); otherwise link from the closest hub note.
6. Link the note in the topic `### Related`.
7. Commit the note changes with a short message, as `AGENTS.md` rule 6 says. Do
   not bundle them with skill or code changes.
8. Report one line: `vault: updated [[restic]] (forget/prune, restore --target)`
   or `vault: new [[systemd-analyze]]`.

## Style

- Filename English kebab-case, content Russian, headings English.
- Tags from the vault white-list, maximum three; `type: resource`; no folder
  tag. The template's `[linux]` is a default, not a rule.
- No first person, no "нужно", "можно", "следует"; facts and commands only.
- No em dash as punctuation. Use a comma, colon, or a rephrased sentence.
- Wikilinks only, no relative markdown links.
- One note per tool or concept, not a session dump.
- A card and a note can share a fact. The card is the prompt; the note is the
  reference. Do not duplicate the whole explanation in both.

## Example

Session on restic retention:

- existing `3-resources/linux/utils/restic.md` already has `--keep-*`,
  `--prune`, and `restore --target`;
- add to `### Notes`: `forget` without `prune` does not free space;
  `check --read-data` is expensive on large repos;
- link `[[restic-systemd]]` from `### Related`;
- if the note were new, add it to `linux-moc.md` under `#### Utils`;
- report `vault: updated [[restic]] (forget/prune, check cost)`.
