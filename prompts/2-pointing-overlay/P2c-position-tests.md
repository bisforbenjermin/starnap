---
id: P2c
title: Position tests against known stars (fixtures, replay, and field protocol)
model: opus
effort: high
depends_on: [P2b]
---

# P2c: Position tests against known stars

## Context
P1b produced reference fixtures; P2a produced replay logs and calibration. This prompt closes the
loop from "the math is right" to "the label is on the star in the user's sky".

## Do
1. End-to-end test: replay log + fixture time/site → identifications → assert each named star's
   screen position is within tolerance of its projected reference position (Linux).
2. Golden-sky snapshot tests: for 10 fixed (site, time, pose) tuples, the set of labeled objects
   and their order are stable (catches culling/magnitude regressions).
3. A field-test protocol in `docs/FIELD_TESTS.md`: how a volunteer records a session (in-app
   recorder), points at Polaris/Vega/Sirius/Jupiter/the Moon, and how the recording becomes a new
   regression fixture. Include a results table template.
4. Continuity tests: run every replay through the full per-frame path at 60 Hz and assert the
   metrics in `docs/LIVE_FEED.md`. Add a replay that injects new data mid-pan (TLE refresh,
   ADS-B update, calibration change) to prove there are no jumps.
5. Field protocol also records a 60 s frame-pacing run (dropped frames, p99 frame time).
6. CI job that runs the end-to-end and continuity tests on every PR.

## Acceptance
- End-to-end tests pass on Linux in CI.
- Field protocol reviewed for clarity by reading it as a non-astronomer.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
