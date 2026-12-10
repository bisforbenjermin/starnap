---
id: P3c
title: Aircraft via ADS-B (backend proxy, dead reckoning, latency)
model: opus
effort: high
depends_on: [P1b, P1d]
---

# P3c: Aircraft

## Context
Read `Sources/Aircraft`, `docs/DATA_SOURCES.md` (OpenSky, open feeds, ADS-B Exchange is not
allowed), and P1d's API.

## Do
1. Backend: regional ADS-B proxy with caching that respects the provider's credits; tag each
   field with source and license.
2. Phone: poll the proxy for a radius around the observer (choose radius from line-of-sight
   geometry and altitude), at a rate that balances freshness and battery.
3. Dead-reckon each aircraft from its last report to "now" (great-circle with track, ground
   speed, vertical rate); uncertainty grows with data age; drop when too stale.
4. Barometric vs geometric altitude: convert correctly; document error.
5. Candidates with range, callsign, type (if available), data age, and angular velocity so labels
   glide between reports. When a new report disagrees with the dead-reckoned position, blend over
   150–300 ms (F7); never snap. Polling and decoding run off the main thread.

## Acceptance
- Dead-reckoning tests against synthetic tracks; stale reports flagged.
- Replay with 5 s report spacing: aircraft label jump ≤ 2 pt per frame (`docs/LIVE_FEED.md`).
- Angular error < 0.2° for a 5 s old report of an aircraft 10 km away at 250 m/s (synthetic test).

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
