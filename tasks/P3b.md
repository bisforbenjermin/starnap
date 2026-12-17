---
id: P3b
title: Satellite visibility, illumination, and brightness
status: ready
model: opus
effort: high
priority: 10
depends_on: [P3a]
prompt: prompts/3-live-movers/P3b-satellite-visibility.md
reads: [prompts/3-live-movers/P3b-satellite-visibility.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/3-live-movers/P3b-satellite-visibility.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
