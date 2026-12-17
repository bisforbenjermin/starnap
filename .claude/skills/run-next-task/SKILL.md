---
name: run-next-task
description: Execute exactly one task from the Starnap task queue (or triage one escalated PR), test-first, then open a PR and stop. Use for scheduled, autopilot or headless runner sessions.
---

# Run next task

Arguments (one of):
- `task=<ID> tier=<t>`: run that task (the autopilot dispatcher passes this).
- `tier=<haiku|sonnet|opus>`: run the next task this tier may take.
- `triage=<PR number>`: Opus only. Unblock one PR labeled `needs-escalation` (section 7).

Follow `AGENTS.md` (shared rules) and `CLAUDE.md` throughout. Use `gh` for GitHub; `GH_TOKEN` is set.

## 0. Preflight
`git checkout main && git pull --ff-only`. If a `task=` was given, read `tasks/<ID>.md` and confirm
its status is `ready`, its dependencies are `done`, and no open PR comes from a `task/<ID>-*`
branch. If any check fails, report why and stop.

## 1. Pick (only without `task=`)
`python3 ops/check_tasks.py --next <tier>` prints the first eligible task id (empty = nothing to do:
report and stop). Skip ids whose task issue is labeled `claimed` by someone else, and ids with an
open PR from a `task/<ID>-*` branch
(`gh pr list --state open --json headRefName`). Read `tasks/<ID>.md` and only the files it links.

## 2. Branch
`git checkout -b task/<ID>-<short-slug>` from `main`.

## 3. Work, test-first
- If the task has a `prompt:` field, execute that prompt file (Opus only), including its Hand-off.
- Otherwise enable the named disabled spec tests, watch them fail, then implement until they pass.
- Never edit guarded paths unless your tier is opus and the task says so.
- Stay inside the task's `touches:` list. Needing more is an escalation trigger. The PR gate also
  enforces this: out-of-scope files send the PR to a human.

## 4. Verify
`make verify` must pass. Two honest failed attempts on the same problem → escalate (step 6).

## 5. Ship
- Set `status: done` in the task file (it takes effect when the PR merges). Do **not** commit
  `tasks/TASKS.md`; a workflow regenerates it on main.
- Commit `<ID>: <title>`, push, and open a PR titled `<ID>: <title>` with the body from
  `.github/pull_request_template.md`. Fill the Decision log (model, effort, choices not dictated by
  the spec, sources, what you verified).
- Stop. CI runs, then the PR gate reviews and merges it or hands it to a human. One task per run.

## 6. Escalate
Set `status: needs-escalation`, write the reason and what you tried under `## Escalation`, commit,
push, and open a **draft** PR titled `<ID>: needs escalation` with the label `needs-escalation`
(keep any useful partial work in it). Stop.

## 7. Triage (`triage=<PR>`, Opus only)
Read the PR, its comments (CI failure, reviewer problems, or the runner's escalation note), its task
file and the diff. Then do exactly one of:
- **Fix it**: check out the PR branch, finish or correct the work, `make verify`, push the commit,
  mark the PR ready if it is a draft (`gh pr ready <PR>`), remove the `needs-escalation` label, and
  comment what you changed. CI re-runs and the gate takes over. You must push a commit; the gate
  only runs after CI.
- **Re-scope**: if the task was mis-specified, rewrite the task file on the PR branch (clearer
  context, bump `model` one tier, or split into new task files), push, remove the label, comment why.
- **Ask a human**: if it needs a product, licensing, privacy or budget decision, or you would be
  guessing, add the label `needs-human` and comment one clear question with the options and your
  recommendation. The autopilot will not touch it again until a human removes that label.
Never loosen a test or tolerance to unblock a PR. Stop after one PR.
