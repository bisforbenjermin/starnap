---
id: P2d
title: Off-screen objects and investigation (arrows, search, below-horizon, time scrub)
status: ready
model: opus
effort: high
priority: 10
depends_on: [P2b]
prompt: prompts/2-pointing-overlay/P2d-offscreen-investigation.md
reads: [prompts/2-pointing-overlay/P2d-offscreen-investigation.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/2-pointing-overlay/P2d-offscreen-investigation.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
