---
id: P4a
title: On-device detection (Core ML)
model: opus
effort: high
depends_on: [P1a]
---

# P4a: On-device detection

## Context
Read `Sources/Detection`, `docs/DATA_SOURCES.md` (CV model row), `CLAUDE.md` licensing rules.
**Ultralytics YOLO is AGPL and must not be used.** Pick a permissively licensed detector.

## Do
1. Choose a detector (e.g. YOLOX, an Apache-2.0 RT-DETR implementation, or a small custom model)
   by license, Core ML conversion path, and A15 latency. ADR with numbers.
2. Classes for the sky: aircraft, helicopter, bird, drone, balloon, point light (night), satellite
   streak (long exposure), cloud, lens artifact. Define a dataset plan: open datasets with
   compatible licenses, plus synthetic overlays; document every dataset's license.
3. Night handling: point-source detector on raw frames (brightness + motion across frames) that
   does not need a neural net; fuse with the model.
4. Run every Nth frame within budget (target ≤ 15 ms per inference on A15) on a background queue;
   never block rendering (F4). Drop frames for CV, never for display. Under thermal pressure lower
   the CV rate first (F11).
5. Evaluation set and metrics (precision/recall per class, false positives per minute of sky).

## Acceptance
- Core ML model loads and runs in a test app build; latency recorded.
- Detector protocol tests on Linux with a fake model.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
