---
id: P4b
title: Association of detections with known objects, and unknown flagging
model: opus
effort: max
why_max: >
  Decides "this blob is the ISS" vs "unidentified". Requires probabilistic gating under large,
  anisotropic pointing uncertainty, motion consistency across frames, and calibrated combined
  confidence. Errors produce false UFO flags or hide real unknowns, and feed the public database.
depends_on: [P4a, P3d, P2a]
---

# P4b: Association and unknowns

## Context
Read `Sources/Fusion`, `Sources/StarnapCore/Provenance.swift`, P2a's uncertainty model,
P3d's per-source confidences.

## Do
1. Formulate association as an assignment problem: detections × candidates with likelihoods from
   angular distance (Mahalanobis, using heading-dominated covariance), apparent motion, magnitude
   or size, and class compatibility. Include a "no known object" hypothesis with an explicit prior.
2. Track detections across frames (simple multi-target tracker); associate tracks, not single frames.
   Label identity must be stable (F10 in `docs/LIVE_FEED.md`): switch only when the new hypothesis
   wins by a margin for ≥ 0.5 s; never flicker between two candidates.
3. Use well-associated bright stars/planets in view to refine heading online (feed back to P2a's
   calibration) and shrink gates.
4. Combined confidence: derive the formula, then calibrate it (reliability diagrams on a labeled
   replay set). Document how `Identification.confidence` should be read.
5. Unknown flagging rules: when to mark `isUnidentified`, minimum track length, and what evidence
   gets attached so a later reviewer can re-run the decision.
6. **Adversarial review**: list the top failure modes (planes on the edge of feed coverage, Starlink
   trains, Venus at dusk, reflections, birds at night) and how each is handled or flagged.

## Acceptance
- Replay tests: ISS and a synthetic aircraft associate correctly; an injected unexplained moving
  light is flagged; Venus is never flagged as unknown.
- Replay: no label identity flips on a Starlink train or two crossing aircraft.
- Calibration plot in the PR; expected calibration error target stated and met on the replay set.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
