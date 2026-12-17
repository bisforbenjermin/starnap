---
id: P3d
title: Tap for details, confidence, and data age
status: ready
model: opus
effort: high
priority: 10
depends_on: [P2b, P3a, P3c]
prompt: prompts/3-live-movers/P3d-details-confidence.md
reads: [prompts/3-live-movers/P3d-details-confidence.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/3-live-movers/P3d-details-confidence.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
