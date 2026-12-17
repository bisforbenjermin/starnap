---
id: P1d
title: Backend and open aerial-object database architecture
status: ready
model: opus
effort: high
priority: 10
depends_on: [P1a]
prompt: prompts/1-architecture/P1d-backend-open-db.md
reads: [prompts/1-architecture/P1d-backend-open-db.md, AGENTS.md, docs/ARCHITECTURE.md]
verify: make verify
touches: [docs/**, Sources/**, Tests/**, Tools/**]
claimed_by:
---

## Context
Design step from the build plan. Run the prompt file exactly; it is self-contained.

## Do
Execute `prompts/1-architecture/P1d-backend-open-db.md` with `--model claude-opus-5-5 --effort high`.

## Acceptance
- Everything under **Acceptance** in the prompt file.
- The prompt's **Hand-off** is done: follow-up tasks exist in `tasks/` and pass `python3 ops/check_tasks.py`.

## Escalation
Needs a user decision mid-way: hosting provider and monthly budget; dataset license (CC BY 4.0 vs ODbL). Ask, then pause with `status: needs-escalation` until answered.
