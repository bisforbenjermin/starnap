---
id: P2d
title: Off-screen objects and investigation (arrows, search, below-horizon, time scrub)
model: opus
effort: high
depends_on: [P2b]
---

# P2d: Things not in view, and investigation

## Context
The user wants to find and investigate objects that are not currently in the camera view,
including ones below the horizon and community-reported unknowns. Read `Sources/Navigator`.

## Do
1. **Off-screen indicators**: for selected or notable targets outside the FOV, compute the screen-edge
   anchor and arrow angle from the great-circle direction (not naive alt/az differences; handle the
   zenith and wrap-around at azimuth 0/360). Show angular distance. Below-horizon targets get a
   distinct style and "below horizon, rises at hh:mm".
2. **Search and lookup**: `SkySearch` across stars (names, Bayer, HIP), planets, satellites
   (name, NORAD id), aircraft (callsign, icao24), and community sightings (cluster id). Selecting
   a result pins an off-screen arrow until it is centered.
3. **Investigation view**: for any object or unknown, show its track over the last N minutes and
   predicted next minutes, its provenance, and nearby known objects that could explain it.
4. **Time scrub**: shift the sky ±24 h (stars, planets, satellites) with a clear "not live" banner;
   aircraft and CV disabled while scrubbed.
5. Arrows obey the seamless-feed rules (`docs/LIVE_FEED.md`): filtered, no flicker at the frame
   edge (hysteresis between on-screen label and edge arrow), smooth hand-off when a target enters view.
6. Notable-object feed (optional): next ISS pass, bright flares, new corroborated sightings nearby.

## Acceptance
- Navigator tests (Linux): arrow direction correct in all 8 compass sectors, at the zenith, and
  across azimuth wrap; search ranking tests.
- Below-horizon rise/set times match fixtures within 1 minute.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
