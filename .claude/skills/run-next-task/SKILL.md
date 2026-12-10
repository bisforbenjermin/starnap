---
name: run-next-task
description: Execute exactly one task from the Starnap task queue (tasks/TASKS.md) at or below the given model tier, test-first, then open a PR and stop. Use for scheduled or headless runner sessions.
---

# Run next task

Argument: `tier=<haiku|sonnet|opus>` (default sonnet). Follow `CLAUDE.md` throughout.

## 0. Preflight
- `git checkout main && git pull --ff-only`.
- Circuit breaker: list open and recently closed PRs whose branch starts with `task/`. If the last
  3 runner PRs all failed CI or ended in escalation, do no work; report that and stop.
- If tier is `opus`: first triage every task with `status: needs-escalation` (see
  `ops/EXECUTION.md#escalation-ladder`), then review open runner PRs for correctness against their
  task's acceptance, then continue.

## 1. Pick
`python3 ops/check_tasks.py --next <tier>` prints the first eligible task id (empty = nothing to do:
report and stop). Skip any id that already has an open PR from a branch named `task/<ID>-*`
(`gh pr list --state open --json headRefName`); take the next eligible one instead.
Read `tasks/<ID>.md` and only the files it links.

Task state lives on `main`, so it changes when PRs merge: a merged task PR sets `status: done`;
a merged escalation PR sets `status: needs-escalation`. Open PRs are the "claimed" signal.

## 2. Branch
Create branch `task/<ID>-<short-slug>` from `main`.

## 3. Work, test-first
- If the task has a `prompt:` field, execute that prompt file (Opus only).
- Otherwise enable the named disabled spec tests, watch them fail, then implement until they pass.
- Never edit guarded paths unless your tier is opus and the task says so.
- Stay inside the task's `touches:` list. Needing more is an escalation trigger.

## 4. Verify
`make verify` must pass. Two honest failed attempts on the same problem → escalate (step 6).

## 5. Ship
- Set `status: done` in the task file (it takes effect when the PR merges), run
  `python3 ops/check_tasks.py --write`, commit with message `<ID>: <title>`, push.
- Open a PR titled `<ID>: <title>` using `.github/pull_request_template.md`; fill the Decision log
  (model, effort, choices not dictated by the spec, what you verified).
- Stop. One task per run.

## 6. Escalate
Set `status: needs-escalation`, write the reason and what you tried under `## Escalation`,
regenerate the index, commit, push, and open a **draft** PR titled `<ID>: needs escalation` with
the label `needs-escalation` (keep any useful partial work in it). Stop.

Opus triage reads open PRs labeled `needs-escalation`, answers or re-tiers the task on that
branch, and either finishes the work or merges just the task-file change so the queue reflects it.
