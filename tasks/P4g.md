---
id: P4g
title: Open aerial-object database (schema, public API, exports)
status: ready
model: opus
effort: high
priority: 10
depends_on: [P1d, P4c, P4d, P4e]
prompt: prompts/4-vision-verification/P4g-open-database.md
reads: [prompts/4-vision-verification/P4g-open-database.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/4-vision-verification/P4g-open-database.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
