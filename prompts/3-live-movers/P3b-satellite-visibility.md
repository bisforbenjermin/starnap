---
id: P3b
title: Satellite visibility, illumination, and brightness
model: opus
effort: high
depends_on: [P3a]
---

# P3b: Is the satellite actually visible?

## Do
1. Earth-shadow test (cylindrical vs conical umbra/penumbra; choose and justify), observer
   darkness from `SkyConditions`.
2. Magnitude estimate from standard/intrinsic magnitude, range and phase angle where data exist;
   unknowns get a conservative default and are styled as "may be too faint".
3. Pass prediction (rise, culmination, set, enters shadow) for the Navigator feed.
4. Flare/glint: out of scope unless cheap; note it.

## Acceptance
- Shadow-entry time for an ISS fixture pass within 5 s of reference; pass times within 30 s.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
