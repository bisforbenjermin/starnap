---
id: P2b
title: Sky labels in view under 100 ms (stars, constellations, planets, Sun, Moon)
status: ready
model: opus
effort: high
priority: 10
depends_on: [P2a, P1c]
prompt: prompts/2-pointing-overlay/P2b-sky-labels.md
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/2-pointing-overlay/P2b-sky-labels.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
