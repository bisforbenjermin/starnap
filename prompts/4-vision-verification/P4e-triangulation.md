---
id: P4e
title: Triangulation from multiple observers (static and moving objects)
model: opus
effort: max
why_max: >
  3-D geometry with per-ray angular uncertainty dominated by phone compass error, imperfect time
  sync, and moving targets. Weak geometry must produce "no fix", never a confident wrong position
  that then enters a public database.
depends_on: [P4d, P1b]
guarded: true
---

# P4e: Triangulation

## Context
Read `Sources/Sightings` (`BearingObservation`, `TriangulatedFix`, `Triangulator`),
`docs/COORDINATES.md` (ECEF/ENU), and P4d's clustering rules.

## Do
1. Static case: weighted least-squares closest point to N rays in ECEF; covariance from per-ray
   angular uncertainty (anisotropic: heading ≫ tilt) and observer position uncertainty.
2. Geometry checks: reject when the maximum intersection angle is below a threshold or the
   covariance is degenerate; report why.
3. Time alignment: observers' clocks and report times differ; for moving objects solve for position +
   constant velocity over a window using track samples (az/el over time) from each observer.
4. Robustness: outlier rejection (one observer pointing at a different object), chi-square
   consistency test feeding P4d's fit residual.
5. Distance-only sanity: a fix below ground or beyond plausible range for the object class is flagged.
6. Synthetic test generator: random aircraft/balloon/satellite truths, observer layouts, realistic
   noise; report fix error vs predicted covariance (coverage should match 1σ/2σ).

## Acceptance
- Synthetic suite: 2σ coverage within 90–98% for the static and moving cases.
- Near-collinear layouts return no fix.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
