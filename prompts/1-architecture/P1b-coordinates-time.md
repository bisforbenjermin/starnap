---
id: P1b
title: Coordinate frames and time scales (spec, reference implementation, fixtures)
model: opus
effort: max
why_max: >
  Every label depends on this chain of ~8 transforms. Errors are silent (labels land "near" the
  right star), compound, and are easy to rationalize. Requires derivations and an error budget,
  not just code.
depends_on: [P1a]
guarded: true
---

# P1b: Coordinate frames and time scales

## Context
Read `docs/COORDINATES.md` (the questions you must answer), `Sources/StarnapCore`,
`Sources/Ephemeris/Ephemeris.swift`, and `Tools/fixtures/README.md`.

## Goal
A written spec plus a pure-Swift reference implementation that takes catalog stars, solar-system
bodies, SGP4 TEME vectors and WGS84 points to topocentric apparent alt/az, matching an
independent reference (Skyfield with DE440s, or Astropy) to < 1 arcminute.

## Do
1. **Spec first.** Fill in `docs/COORDINATES.md`: every frame, every transform, the model chosen
   at each step (e.g. truncated IAU 2000B nutation vs full 2000A), and an **error budget table**
   in arcseconds. Justify each simplification against the 5–15° compass error and the 1′ target.
2. **Time.** Implement UTC→TT (bundled leap-second table with an expiry date and a test that fails
   when it is stale), UTC→UT1 (IERS ΔUT1 input with a fallback of 0 and a known bound), and ΔT for
   time scrub outside the IERS range.
3. **Fixtures before code.** Extend `Tools/fixtures/generate.py` (task T-001 may have started it)
   so it emits reference alt/az for: 30 bright stars, Sun, Moon, all planets, 3 satellites from
   fixed OMM sets, 3 synthetic aircraft, at 6 sites (include high latitude, southern hemisphere,
   high altitude) and 8 times (include a leap-second boundary). Commit the JSON.
4. Implement `FrameTransformer` and the Sun/Moon/planet `EphemerisProvider` (choose series vs JPL
   coefficients by accuracy and bundle size; record it in an ADR).
5. Refraction: choose a model (e.g. Bennett/Saemundsson with pressure/temperature), define behavior
   below −1° altitude, and test it.
6. **Self-review pass**: list the five most likely sign/convention mistakes in your code (e.g.
   longitude sign, GMST vs GAST, TEME definition, aberration direction, azimuth origin) and show
   the test that would catch each.

## Acceptance
- All fixture tests pass on Linux: stars/planets < 1′, Sun/Moon < 1′, satellites < 0.01° given
  identical elements, aircraft < 0.01°.
- `docs/COORDINATES.md` contains the error budget and every convention, unambiguously.
- p95 time to transform 5,000 stars < 5 ms on CI (record the number; on-device check in P2b).

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
