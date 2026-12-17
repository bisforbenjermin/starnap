---
id: P2a
title: Sensor fusion, true-north pointing, and star-alignment calibration
status: ready
model: opus
effort: max
priority: 10
depends_on: [P1b]
prompt: prompts/2-pointing-overlay/P2a-sensor-fusion.md
reads: [prompts/2-pointing-overlay/P2a-sensor-fusion.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/2-pointing-overlay/P2a-sensor-fusion.md` with `--model claude-opus-5-5 --effort max`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
