---
name: news
description: Current news briefs and fact-checking of drafts. Use when the user asks what happened, for recent events, or asks to verify news claims. Searches, reads full sources, cites every fact, and separates facts from analysis.
---

# News

The user writes freely; this skill does the searching and checking. Never answer a time-sensitive question from model memory.

## Modes

- **Brief**: the user asks about an event or a topic. Produce a short cited brief.
- **Check**: the user pastes a draft or a text from another model. Extract factual claims, verify them, return a patch table. Do not rewrite the draft unless asked.

## Brief

1. **Parse.** Topic, region, time window, answer language. Default: last 7 days, global, the user's language. Ask one short question only if the topic is ambiguous.
2. **Search.** One query at a time, key terms. Start broad, read the results, then one targeted query. Budget: 3 searches. For a bigger story use `deep-research`.
3. **Read.** Fetch the full text of the 2-3 best results. Do not judge by snippets. On 403 or paywall, take another source; never cite an article you did not read.
4. **Extract.** Build a claim table: claim, exact quote, source URL, date. Only claims with an exact quote enter the table. Check numbers, dates, names and legal citations against the source.
5. **Verify.** Key claims need two independent sources or a "one source" mark. Official, statistical and legal claims need a primary source. Social media, blogs and aggregators are leads, not sources. If sources conflict, show both.
6. **Write.** Answer first, 3-6 lines. Facts with inline links and dates. Analysis in a separate labelled block. A "not confirmed / conflicting" block at the end.

Save fetched texts under `~/.local/share/pi/news/<slug>/source-N.txt` and the claim table as `claims.json` when you will run `scripts/verify_claims.py`.

## Check

1. List the factual claims in the draft. Ignore opinions, predictions and rhetoric.
2. Check the draft against itself: contradictions, repeated names or numbers with different values, mixed languages.
3. Group claims by topic. One search per group, at most 3 searches total.
4. For each claim: confirmed / inaccurate / outdated / unsupported / opinion.
5. Give the correction with an exact quote and a link. If the claim is true but the wording is off, say what is off.
6. Do not rewrite the whole text. Return a patch list; rewrite only if the user asks.
7. Flag machine-translation artifacts: wrong names, wrong numbers, leftover foreign words.

## Rules

- No source, no fact. A guess is labelled a guess.
- Model memory is not a source for recent events.
- Prefer primary sources over retellings.
- Date every source; old sources are weak for fast-moving stories.
- Do not cite a search snippet as if you read the article.
- Do not use social media as the only source.
- If the budget is spent and the answer is incomplete, say what is missing and ask before more searches.
- Answer in the user's language; keep quotes in the original language, translate in brackets if needed.

## Files

- `references/sources.md` — source tiers and what to trust.
- `references/output.md` — brief and check templates.
- `scripts/verify_claims.py` — quote and number check for a saved claim table.
