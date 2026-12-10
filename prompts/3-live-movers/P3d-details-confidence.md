---
id: P3d
title: Tap for details, confidence, and data age
model: opus
effort: high
depends_on: [P2b, P3a, P3c]
---

# P3d: Details, confidence, data age

## Do
1. Tap/hover hit-testing that accounts for label uncertainty (bigger targets for uncertain objects).
2. Details sheet: name, kind, distance/altitude, speed, data age ("position from 7 s ago"),
   confidence with a plain-language reason, all evidence (`Provenance` list), and "why not X"
   for the runner-up candidate.
3. Confidence per source using the semantics fixed in P1a (calibration of combined confidence is
   P4b's job; here, per-source values with documented formulas).
4. Weather/cloud context (WeatherKit or Open-Meteo, per P1c) reduces confidence for "should be
   visible" claims.
5. The live feed keeps running at full rate under the details sheet (sheet is a partial overlay,
   the selected object stays highlighted and tracked).
6. Accessibility: VoiceOver reads labels and directions ("Jupiter, 20 degrees left, 10 up").

## Acceptance
- Snapshot/unit tests for formatting of data age and confidence text.
- Each displayed label has non-empty provenance (test enforces it).

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
