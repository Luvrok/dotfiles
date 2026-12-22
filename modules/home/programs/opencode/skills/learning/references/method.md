# Method

The session loop in `SKILL.md` is a compression of this model. Read it when the
target is new, when a probe contradicts the plan, or when the learner is stuck.

## Held, goal, gap

- **Held.** A claim the learner accepts as obviously true and can reconstruct
  without help. Held claims are the only safe base for new teaching.
- **Goal.** The understanding the block must reach, stated as a claim to derive
  or a task to perform. "Understand restic retention" is not a goal; "explain
  why `forget` removes snapshots but not data, why `prune` removes only data no
  remaining snapshot references, and configure a policy that keeps what you
  need" is.
- **Gap.** A missing or wrong prerequisite between held and the goal.

Held is shown by unaided reconstruction: the learner answers, predicts, applies,
or derives. Recognition, familiarity and "I read about it" are not evidence.
Levels of evidence are in `assessment.md`.

## Propositions and steps

- Knowledge is claims plus the inferences that connect them. A claim attached to
  nothing is fragile; a claim inside a chain is held by its relations.
- A **reasoning step** is one new claim C that follows from claims A and B by a
  stated rule. If reaching C needs two inferences, split it into two steps.
- A step lands as self-evident when every premise is held: the learner sees why C
  must be true, not just that the tutor says so.
- A claim that cannot be derived from anything held becomes a **foundation**:
  state it plainly, motivate it with a problem or observation, and mark it as
  accepted, not derived. Never smuggle a foundation in as if it followed.

## Probe

- Probe the dependencies of today's target, not the whole topic.
- Probe only what the learner can plausibly already hold from earlier sessions
  or their background. A new prerequisite is not a quiz question; for a new
  topic open with one free question ("что уже знаешь про X?") or give the
  material before any dependency question.
- For each dependency ask one question that requires reconstruction, then ask
  for the reason. Examples: "почему X?", "что произойдёт, если...?", "как бы ты
  это проверил?"
- Classify each dependency: `held` (unaided, correct reasoning; one probe answer
  is a candidate, promote after a varied surface or a delayed re-test),
  `learning` (correct with a hint, a guess, or incomplete reasoning), `gap`
  (wrong or missing), `new` (not probed yet).
- Stop when the level is clear: 3-6 probes for a new topic, 1-3 for a returning
  one. More probing is interrogation, not diagnosis.
- Record the question, the answer and the reasoning in the session file. A wrong
  answer with a clear misconception is more useful than a bare "no".
- "Не знаю" is a valid diagnostic answer. Stop that branch, classify it `gap`,
  and give the material: 2-5 sentences of explanation plus the exact source
  section, article or long-form video part. Wait while the learner reads or
  watches, then ask a fresh check. Never stack another cold question.
- For a new topic or unfamiliar domain, a short orientation and one primary
  source shown to the learner come before the first content question.
  Orientation sets the map; the material gives them something to study. Do not
  teach the target yet.

## Plan

- Build the **minimal tree**: the smallest set of claims, in the smallest
  derivation depth, from held to the goal.
- Prune twice: everything the probe shows is held, and everything not on the path
  to the goal, however interesting.
- Order the tree so every node rests only on held nodes or on foundations placed
  before it. If that is impossible, the plan is wrong: re-probe or add the
  missing foundation.
- Two resolutions. The **plan tree** is coarse: a handful of nodes shown to the
  learner. The **reasoning steps** are fine: what is actually taught turn by
  turn. Plan nodes are landmarks, not lesson chapters; do not announce "node 3".
- The plan is a hypothesis. When a probe or a failed check contradicts it,
  re-plan before continuing. Do not defend the plan.
- Write the plan before the first explanation, not after the lesson.

## Teaching step

1. **Predict only on a held base.** Before explaining, ask what the learner
   expects when the claim attaches to something held and they can make an
   informed prediction. On unfamiliar material skip it: never ask the learner
   to guess what they have not studied.
2. **One step with its source.** 2-5 sentences: one new claim and one inference
   from a held claim, plus the exact source passage or video part (docs page,
   article, long-form video with section or timestamp). Wait while the learner
   reads or watches; answer their questions. Novice: a worked example;
   competent: a problem first. No meta-narration about the method. The source is
   part of the material, not only a row in `Resources`.
3. **Check.** A free-recall or application question that requires reconstructing
   the step, not recognizing it. Then ask "почему?".
4. **Repair or continue.** Wrong: locate the exact broken premise, re-teach that
   premise, re-check with a new surface story. A "не знаю" means missing
   material, not a slip: give the explanation and source, wait, then re-check
   with a simpler question. Never teach step N+1 on an unheld step N.
5. **Fade.** Worked example, completion problem, independent problem, transfer
   problem in a new context.

One check per reasoning step is the default. If the learner is clearly fluent
and the step is trivial, a check on every second step is acceptable, but never a
multi-step lecture followed by one check.

## Self-evidence

- The block's terminal condition is that the goal feels obviously true, not
  merely familiar.
- Test it: the learner derives the goal from held claims, explains why it must be
  so, and answers a transfer question without notes.
- Recitation without derivation is memorization. Mark it `learning`, not
  `held`, and schedule a return.
- "Понятно" is not evidence. Ask for the derivation.

## Balance

The goal is a capability, not expertise in the whole tool. A topic ends at the
capstone, not when the documentation ends.

- **Depth.** Learn the nodes on the path, one working alternative, and one common
  trap. Every other flag, feature and edge case is `off-path` by design, not a
  backlog.
- **Breadth.** One active new topic at a time. Queue the others; do not run two
  new topics in parallel.
- **Session.** Explanation and practice in the same block. A session of only
  reading or only tasks is unbalanced.
- **Review.** Anki continues alongside new material. Keep new cards within the
  limit; a growing backlog is a signal to stop adding, not to study more.
- **Stop.** The capstone passes, the goal is self-evident, or the user says
  enough. Do not continue because the tool has more flags.

## Effort

- The learner's effort goes into the material: predicting, reconstructing,
  applying. It does not go into logistics.
- The agent owns planning, sourcing, fact-checking and ordering. Find the primary
  source, verify the version, cut the resource list to what the objective needs.
- Do not confuse removing logistics with removing struggle. The material should
  be hard; the path to it should not be.
