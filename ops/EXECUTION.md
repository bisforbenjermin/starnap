# Perpetual execution: strong model plans, cheap models build

**Principle: pay for hard thinking once, then execute cheaply forever.** Opus (max effort where
flagged) writes designs, frozen contracts and *failing tests*, then breaks the rest into small
tasks. Sonnet and Haiku make those tests pass, one task per run, in a loop. Anything that needs
judgment climbs an escalation ladder instead of being guessed.

## The pieces

| Piece | Where | Role |
|---|---|---|
| Conventions | `CLAUDE.md` (also `AGENTS.md`) | Rules every runner obeys: loop, escalation, guarded paths, architecture, licensing |
| Plan | `prompts/` | 19 design prompts (Opus). Each ends with a Hand-off that creates cheap tasks |
| Queue | `tasks/*.md` + generated `tasks/TASKS.md` | One file per task: model, effort, deps, touched files, acceptance |
| Queue checker | `ops/check_tasks.py` | Validates tasks, blocks cheap tasks on guarded paths, regenerates the index, picks next task |
| Guarded paths | `ops/guarded-paths.txt` | Files only Opus/Fable tasks may change |
| Runner | `.claude/skills/run-next-task/SKILL.md` | The loop body: pick → claim → test-first → verify → PR → stop |
| CI | `.github/workflows/ci.yml` | Linux + macOS build/test, lint, queue check. A runner's PR must be green |
| Scheduler | one of the options below | Fires the runner periodically |
| Audit trail | PR template "Decision log" + task files in git | Every AI decision is recorded with model and effort |

## Choosing a model

| Tier | Use for | Examples |
|---|---|---|
| **haiku** (low–medium) | Mechanical, fully specified, no judgment | link fixes, renames, lint fixes, regenerating fixtures, formatting data files |
| **sonnet** (high) | Implementing against tests Opus already wrote; well-documented algorithms | SGP4 port, parsers, network clients, SwiftUI wiring, backend endpoints from OpenAPI |
| **opus** (high) | Design prompts; any guarded path; reviewing escalations; cross-module refactors | P1a, P1c, P2b, P3*, P4a, P4f, P4g |
| **opus** (max) | The six flagged prompts: math, sensor frames, verification formats, adversarial design | P1b, P2a, P4b, P4c, P4d, P4e |
| **fable** | Second opinion on a max prompt's output, or a task Opus escalated twice | review of P4c formats before first anchor |

Rule of thumb for Hand-offs: if a task's acceptance is "these tests pass" and the tests exist, it is
Sonnet. If it is "these tests pass" and the change is a list of edits, it is Haiku. If someone has
to decide what "right" means, it is Opus.

## Escalation ladder

`haiku → sonnet → opus high → opus max → fable → human`

A runner stops and sets `status: needs-escalation` (reason in the task's `## Escalation`) on any
trigger listed in `CLAUDE.md`. The next **Opus-tier run triages first**: for each escalated task it
either answers the question in the task file and resets it to `ready` (same tier), bumps `model`
one tier, splits it, or, for product decisions, asks the human. A task escalated twice at Opus goes
to Fable or the human; never loop.

Circuit breaker: if the last 3 runs ended in failed CI or escalation, the runner does no new work
and reports instead (the skill checks recent `task/*` PRs).

## Running the loop (pick one; all use the same skill)

**A. Claude Code cloud scheduled task (simplest with a Claude subscription).** Create two
scheduled tasks on this repo:
- every 4–6 hours, model Sonnet 5.5, effort high, prompt `/run-next-task tier=sonnet`
  (Haiku tasks are allowed at that tier too).
- once a day, model Opus 5.5, effort high, prompt `/run-next-task tier=opus` (triage escalations,
  run the next design prompt, review open runner PRs). Set effort to max manually for the six
  flagged prompts, or run those interactively.
Cloud containers need the Swift toolchain host (download.swift.org) allowed in the environment's
network settings, or Swift installed by its setup script; otherwise use option B.

**B. GitHub Actions** (`.github/workflows/agent-runner.yml`). Add `ANTHROPIC_API_KEY` (or
`CLAUDE_CODE_OAUTH_TOKEN`) and, so CI runs on agent PRs, a fine-grained `STARNAP_BOT_TOKEN`.
Dispatch manually with a tier, or uncomment the cron. Concurrency is 1.

**C. Local loop** (`ops/loop.sh`): runs the skill headless N times with a pause between runs.

**D. githubclip** (optional, if you prefer GitHub Issues + Projects as the queue). Its heartbeat
maps issue labels to personas with a model and effort each. `ops/githubclip/` has three personas
matching our tiers (architect = Opus max/high, implementer = Sonnet, chore = Haiku). It needs a
GitHub Project v2 and the GitHub MCP plugin. If you use it, mirror tasks to issues with the same
ids and keep `tasks/` as the source of truth for acceptance criteria. Recommendation: start with
A or B; adopt githubclip only if you want the board view.

## Merge policy
- CI green is required. A human (or an Opus review run) merges.
- PRs touching guarded paths need human review, always.
- Runner PRs never change `CLAUDE.md`, `ops/`, workflows or tolerances.

## Cost controls
One task per run, `--max-turns 150`, concurrency 1, ≤ ~300 changed lines per task, CLAUDE.md kept
short, task files self-contained so runners do not read the whole repo.

## Bootstrapping (now)
1. Make the repo public when you are ready (Settings → General → Danger Zone → Change visibility).
2. Run **P1a** interactively on Opus high. Review its PR.
3. Start the Sonnet loop: T-001 (fixtures) and T-002 (SGP4) are ready and independent of P1a.
4. Run **P1b** on Opus max, then P1c, P1d, P4a (parallel) on Opus high. The queue fills itself from their Hand-offs.
