---
id: P4d
title: First-reporter stamps, corroboration scoring, Sybil resistance, and location privacy
status: ready
model: opus
effort: max
priority: 10
depends_on: [P4c]
prompt: prompts/4-vision-verification/P4d-community-stamps.md
reads: [prompts/4-vision-verification/P4d-community-stamps.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/4-vision-verification/P4d-community-stamps.md` with `--model claude-opus-5-5 --effort max`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
