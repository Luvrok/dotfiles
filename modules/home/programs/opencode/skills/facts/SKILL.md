---
name: facts
description: Ground exact facts in tool output before writing: dates, places, numbers, awards, titles, names. Use for people profiles, biographies, filmographies, or whenever a note states verifiable facts.
---

# Facts

Never write an exact date, number, award count, place or title from model memory. Get it from a tool in this session.

## People and profiles

1. Run:
   `python3 ~/.config/opencode/skills/facts/scripts/wiki_facts.py "Name"`
   Use the exact English Wikipedia title as `Name` (for example `Tom Cruise`, `Max Richter`).
2. Copy values from the output: `Born`, `Birthplace`, `Citizenship`, `Occupations`, `Years active`. The Russian label comes first; do not convert months or dates by hand.
3. If a field is missing or the script fails, leave the field out. If the script returns only a year, write only the year. Never guess the day or month.
4. Other facts (awards, gross, filmography, key works): verify with web search and read the source. If there is no source, omit the fact or mark it `не проверено`.

## After writing

Run:
`python3 ~/.config/opencode/skills/facts/scripts/wiki_facts.py --check path/to/note.md`

Every `**Born:**` and `**Years active:**` line must print `OK`. If it prints `MISMATCH`, replace the value with the script's value and run the check again.

## Rules

- Script output is the source of truth over your memory and over Wikipedia prose.
- If Wikidata and Wikipedia disagree, the script prints `WARNING`: keep the year only or mark the date unverified.
- Do not invent a source URL.
