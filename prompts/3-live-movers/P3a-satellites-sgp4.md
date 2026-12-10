---
id: P3a
title: Satellite element sets and SGP4 integration
model: opus
effort: high
depends_on: [P1b, P1d]
---

# P3a: Satellites and SGP4

## Context
Read `Sources/Satellites`, `docs/DATA_SOURCES.md` (CelesTrak/Space-Track rows),
`docs/COORDINATES.md` section 3. Task T-002 may already have ported SGP4; review it critically.

## Do
1. Review (or finish) the pure-Swift SGP4/SDP4 port against Vallado's verification vectors,
   including deep-space and error cases. Confirm OMM input with 6-digit NORAD ids.
2. Client for the backend satellite bundle (P1d): fetch, verify signature, cache on disk, expose
   `dataTimestamp` per object. Offline: keep using the last bundle with growing uncertainty.
3. Positional uncertainty vs element age: model it (along-track dominated) and set
   `SkyCandidate.positionalUncertainty` accordingly.
4. Provider: for the observer, compute candidates for objects above the horizon at ~10 Hz for
   those near the view and ~0.2 Hz for the rest; budget the CPU. Publish angular velocity so the
   frame path can extrapolate every frame (satellites move up to ~1°/s; they must glide, not step).
5. A new element set or bundle refresh must not make a satellite jump: blend the correction (F7).

## Acceptance
- Vallado vectors within 1e-6 km (or the documented tolerance of the reference code).
- ISS fixture position matches P1b's reference within 0.01° for identical elements.
- 25k objects screened in < 50 ms off the frame path on CI.
- Replay: ISS label continuity metrics (`docs/LIVE_FEED.md`) pass across a bundle refresh.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
