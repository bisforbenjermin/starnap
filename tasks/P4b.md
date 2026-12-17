---
id: P4b
title: Association of detections with known objects, and unknown flagging
status: ready
model: opus
effort: max
priority: 10
depends_on: [P4a, P3d, P2a]
prompt: prompts/4-vision-verification/P4b-association-unknowns.md
reads: [prompts/4-vision-verification/P4b-association-unknowns.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/4-vision-verification/P4b-association-unknowns.md` with `--model claude-opus-5-5 --effort max`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
