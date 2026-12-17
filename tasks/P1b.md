---
id: P1b
title: Coordinate frames and time scales (spec, reference implementation, fixtures)
status: ready
model: opus
effort: max
priority: 10
depends_on: [P1a]
prompt: prompts/1-architecture/P1b-coordinates-time.md
reads: [prompts/1-architecture/P1b-coordinates-time.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/1-architecture/P1b-coordinates-time.md` with `--model claude-opus-5-5 --effort max`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
