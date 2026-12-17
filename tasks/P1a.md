---
id: P1a
title: Contracts and module boundaries
status: done
model: opus
effort: high
priority: 10
depends_on: []
prompt: prompts/1-architecture/P1a-contracts.md
reads: [prompts/1-architecture/P1a-contracts.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/1-architecture/P1a-contracts.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and `tasks/TASKS.md` is regenerated.

## Escalation
