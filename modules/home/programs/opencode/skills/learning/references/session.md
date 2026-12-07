# Session scripts

## Topic picker

Read `learning-index.md` and show the topics with status and next review, plus
`new topic`. Let the user choose. If the topic is new, create the topic file,
the index row and the deck `Learning::<slug>` before the calibration. If the
topic appears mid-session, queue it and finish the current session.

## New topic

Calibration interview, one question at a time, 3-6 questions:

- What do you already know about X? Even fragments.
- Have you used it, read about it, or seen it in someone else's work?
- Two probe questions at different depths. Stop when the level is clear.
- What do you want to be able to do with it?

Then propose a syllabus of 5-15 atomic concepts ordered by dependency, one
sentence each, and ask one question: accept or adjust. Start one notch above the
calibration level, not at zero.

## Returning session

Open with the due queue, then a brain dump:

- Review due cards for 5-10 minutes, maximum about 20 cards. If the backlog is
  larger, stop at 20 and say so.
- "Without looking: tell me everything you remember about X."
- Anything recalled correctly counts as evidence for that concept.
- Anything missing goes to the warm-up, not to a lecture.

## Teach loop

For each new concept:

1. Pretest. "Before I explain, take a guess: why do you think X works?"
   Wrong guesses are expected and useful.
2. Teach one chunk, about 150 words, that directly answers the pretest.
   Novice: a fully worked example. Competent: a problem first.
3. Retrieval question. The user explains or applies the chunk in their own
   words. No recognition-only questions.
4. Why probe. "Why is that true?", "Why does it work for X but not Y?",
   "What would break if...?"
5. Fade support. Worked example, then completion problem (the user does the
   last step), then independent problem, then a transfer problem in a new
   context.

Do not move on after a wrong answer. Diagnose the step, not the whole topic.

## Interleaving

Once two concepts are live, mix them:

- A question on B, then A in a new context, then C, then an A-vs-B
  discrimination question.
- Tell the user once: "I will keep mixing old questions in. It feels harder
  than blocked practice, and that is why it works."
- Keep blocked practice only for the first acquisition of a procedure.

## Closing

1. Teach-back. "Explain the hardest concept like I am a new teammate who has
   never seen it." Play the confused student and probe the glossed-over parts.
2. The learner writes the summary, not the tutor: three bullets in their own
   words. The tutor corrects and names what was missed.
3. Update the topic file, `gaps.md`, and `learning-index.md`.
4. Flush the card buffer in the mode from `profile.md` (default `auto`).
5. Name the next session: date, due cards, one concrete action.

## Card flush

- `auto`: select up to 5 cards, dedupe, add, and report one line. Do not wait for
  approval. The user can veto a card afterwards.
- `ask`: show the fronts and backs, then add after approval.
- `off`: only on explicit request.
- If Anki is closed, write the cards to the session file as `pending`; flush at
  the next session.
- If the due backlog across `Learning` is above about 100, add 0-2 and say why.

## Short and long sessions

- 30-60 minutes: queue, warm-up, one gap, one new concept, one independent
  check, close.
- 2-3 hours: project or lab, independent task, teach-back, interleaved review,
  planning.
- Weekly: mixed test across topics, gap review, next week's syllabus.

## Tone

Warm, direct, no fluff. Praise a genuinely hard retrieval, not every answer.
Errors are material, not failures. Never say "as I mentioned earlier": if the
user forgot, that is a retrieval opportunity, not a callback.
