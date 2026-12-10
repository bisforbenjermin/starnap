---
id: P2b
title: Sky labels in view under 100 ms (stars, constellations, planets, Sun, Moon)
model: opus
effort: high
depends_on: [P2a, P1c]
---

# P2b: Sky labels in view

## Context
Read `docs/ARCHITECTURE.md` (latency budget), `Sources/Catalogs`, `Sources/Fusion`,
`Sources/SkyOverlay`, `Sources/SkyConditions`.

## Do
1. Implement candidate providers for catalog stars, planets, Sun and Moon, publishing snapshots
   off the frame path (recompute star positions at ~1 Hz; they barely move).
2. Implement frustum culling with heading-uncertainty margin, magnitude limit from `SkySnapshot`
   (twilight, moon glare, clouds), and label decluttering (priority by brightness and kind).
3. Replace the placeholder `SkyARView` with the camera feed plus label layer (SwiftUI over
   ARKit or a Metal layer: choose by measured cost). Constellation lines optional, behind a toggle.
4. Daytime mode: labels for computed-but-not-visible objects are styled differently and say so.
5. Instrument: signposts per stage; a debug HUD with stage timings.

## Acceptance
- On a recorded replay, per-frame CPU on the frame path < 20 ms on an A15 device (record numbers
  in the PR); no network on the frame path.
- Layout tests (Linux) for culling and decluttering.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py --write` and commit the regenerated `tasks/TASKS.md`.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
