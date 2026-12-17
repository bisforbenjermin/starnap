# Perpetual execution: strong model plans, cheap models build

**Principle: pay for hard thinking once, then execute cheaply forever.** Opus (max effort where
flagged) writes designs, frozen contracts and *failing tests*, then breaks the rest into small
tasks. Sonnet and Haiku make those tests pass, one task per run, in a loop. Anything that needs
judgment climbs an escalation ladder instead of being guessed.

## The pieces

| Piece | Where | Role |
|---|---|---|
| Conventions | `AGENTS.md` (shared by every agent and person; `CLAUDE.md` imports it) | Rules: task format, escalation, guarded paths, architecture, licensing, Decision log |
| Outside compute | `ops/task_bundle.py`, `task-board.yml`, `contribution-check.yml` | Any LLM, agent or person can claim a task on its issue and contribute; see [Open contribution](#open-contribution) |
| Plan | `prompts/` | 19 design prompts (Opus). Each ends with a Hand-off that creates cheap tasks |
| Queue | `tasks/*.md` + generated `tasks/TASKS.md` | One file per task: model, effort, deps, touched files, acceptance |
| Queue checker | `ops/check_tasks.py` | Validates tasks, blocks cheap tasks on guarded paths, regenerates the index (on main only) |
| Guarded paths | `ops/guarded-paths.txt` | Files only Opus/Fable tasks may change |
| Runner | `.claude/skills/run-next-task/SKILL.md` | The loop body: pick → claim → test-first → verify → PR → stop |
| CI | `.github/workflows/ci.yml` | Linux + macOS build/test, lint, queue check. A runner's PR must be green |
| Autopilot | `.github/workflows/autopilot-dispatch.yml`, `pr-gate.yml`, `ops/autopilot.py` | Starts the next task after every merge, reviews and merges eligible PRs (see [Autopilot](#autopilot)) |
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
trigger listed in `AGENTS.md`. The next **Opus-tier run triages first**: for each escalated task it
either answers the question in the task file and resets it to `ready` (same tier), bumps `model`
one tier, splits it, or, for product decisions, asks the human. A task escalated twice at Opus goes
to Fable or the human; never loop.

Circuit breaker: if the last 3 runs ended in failed CI or escalation, the runner does no new work
and reports instead (the skill checks recent `task/*` PRs).

## Autopilot

The default way to run the plan. After a one-time setup, work flows without anyone saying "go":

```
merge to main ─► Autopilot dispatch ─► Agent runner (one task) ─► PR ─► CI ─► PR gate
      ▲                 ▲  (also hourly,         │                          │
      │                 │   and when a runner    └── escalates ─► draft PR  ├─ eligible: stronger model reviews
      │                 │   finishes)                 (needs-escalation)    │   ├─ approves ─► squash-merge ──┐
      │                 └──────────────── Opus triage run picks it up ◄─────┤   └─ rejects ─► needs-escalation
      │                                                                     └─ not eligible ─► needs-human-merge
      └──────────────────────────────────── you merge ◄──────────────────────────────────────────────┘
```

| Workflow | Trigger | Does |
|---|---|---|
| `autopilot-dispatch.yml` | push to main, runner finished, hourly, manual | Picks the next work (`ops/autopilot.py next`) and starts one runner |
| `agent-runner.yml` | the dispatcher (or you) | Runs `/run-next-task` with the task's own model and effort |
| `pr-gate.yml` | CI finished on a `task/*` PR | Applies the merge policy below |
| `tasks-index.yml` | task files changed on main | Regenerates `tasks/TASKS.md` (task PRs never commit it, so they never conflict) |

**What runs next.** Escalated PRs are triaged first (Opus, high). Then the first ready task in queue
order whose dependencies have merged, at that task's model and effort. Design prompts are tasks too,
so the next Opus prompt starts automatically as soon as its dependencies merge; the six max-effort
prompts start at max. One runner at a time.

**Merge policy (the safety valve).** A task PR merges automatically only if CI passes **and** a
stronger model approves it: Opus 5.5 reviews Haiku and Sonnet work, Fable 5.2 reviews Opus-high work.
It waits for **your** merge (label `needs-human-merge`, with the reasons in a comment) if it:
- changes a guarded path (`ops/guarded-paths.txt`): core types, coordinate math, pointing,
  verification, sightings, privacy docs, ADRs, agent instructions, `ops/`, workflows;
- comes from a max-effort prompt (P1b, P2a, P4b, P4c, P4d, P4e) or one that needs your decision (P1d);
- changes files outside the task's declared `touches`.
Why not let a reviewer model merge those too: guarded paths are where a subtle error silently
corrupts every label or becomes permanent once anchored, and a model reviewing a model shares
blind spots. Your merge there is cheap insurance. Everything else flows.

**What still needs you**
1. Merging `needs-human-merge` PRs: [open list](https://github.com/bisforbenjermin/starnap/pulls?q=is%3Aopen+label%3Aneeds-human-merge).
2. Answering `needs-human` questions (product, licensing, privacy, budget): [open list](https://github.com/bisforbenjermin/starnap/pulls?q=is%3Aopen+label%3Aneeds-human).
   Remove the label after answering in a comment.
3. On-device checks CI cannot do: frame pacing and the field tests in `docs/LIVE_FEED.md` and P2c.
4. Closing an `autopilot` issue after fixing whatever paused the pipeline.
GitHub does not notify you about actions taken with your own token, so bookmark the two lists above.

**Brakes.** Repository variable `STARNAP_AUTOPILOT` (anything but `on` stops everything);
`AUTOPILOT_DAILY_RUNS` (default 8 runner runs per UTC day); `AUTOPILOT_MAX_TIER` (`sonnet` keeps
Opus prompts for when you run them yourself). Three failed runner runs in a row open an
`autopilot` issue and pause the pipeline until you close it.

### One-time setup
1. **Model access.** Add an `ANTHROPIC_API_KEY` repository secret (Settings → Secrets and variables
   → Actions). To bill a Claude subscription instead, run `claude setup-token`, add it as
   `CLAUDE_CODE_OAUTH_TOKEN`, and switch the commented line in `agent-runner.yml` and `pr-gate.yml`.
2. **Bot token.** Create a fine-grained personal access token limited to this repository with
   *Contents*, *Pull requests*, *Issues* and *Actions*: read and write. Add it as `STARNAP_BOT_TOKEN`.
   (PRs and pushes made with the default `GITHUB_TOKEN` do not trigger CI, which would stall the loop.)
3. **Turn it on.** Add the repository variable `STARNAP_AUTOPILOT` = `on` (same settings page, Variables tab).
4. **Make the repo public** (recommended): Actions minutes are free for public repos; on a private
   repo the macOS CI job uses your monthly minutes at 10x.
No branch protection or GitHub auto-merge setting is needed: the gate merges through the API after
its own checks, which also works on private repositories on the free plan.

### Cost
Rough order per task: one runner run plus one review run. Daily cap and max tier bound the spend.
Max-effort design prompts are the expensive runs; set `AUTOPILOT_MAX_TIER=sonnet` to run those
yourself instead.

## Open contribution

Other LLMs, agents and people add compute through GitHub, with no access to this project's Claude setup:

1. **Task board** (`task-board.yml`): every open task in `tasks/` is mirrored to an issue labeled
   `task`, with `available` or `blocked`, its tier and effort, what to read, what it may change and
   how to verify. Comment `/claim` (72-hour hold) or `/release`. Claims expire without a PR. The
   autopilot dispatcher skips claimed tasks, and marks tasks it starts as claimed.
2. **Self-contained prompts** (`ops/task_bundle.py <ID>`): the rules, the task and every file it
   reads in one Markdown prompt, for chat-only models. They answer with a unified diff.
3. **Same checks for everyone** (`contribution-check.yml` + `ci.yml`): scope, test integrity and the
   Decision log are enforced on every PR, including forks, with rules read from main.
4. **Merging**: fork PRs and anything guarded are merged by a maintainer. The autopilot's review
   gate only auto-merges same-repo `task/*` branches, so outside code is never merged unreviewed by a person.

Tier names follow Claude sizes; `AGENTS.md` maps them to other providers.

## Other ways to run the loop

All use the same skill; useful for local work or before the setup above.

**A. Claude Code cloud scheduled task.** A scheduled task on this repo with prompt
`/run-next-task tier=sonnet` (Sonnet 5.5) every few hours. Cloud containers need the Swift toolchain
host (download.swift.org) allowed in the environment's network settings or Swift installed by its
setup script. PRs it opens still go through the PR gate.

**B. Manual dispatch.** Actions → Agent runner → Run workflow, with a task id or empty for "next".

**C. Local loop** (`ops/loop.sh`): runs the skill headless N times with a pause between runs.

**D. githubclip** (optional, if you prefer GitHub Issues + Projects as the queue). Its heartbeat
maps issue labels to personas with a model and effort each. `ops/githubclip/` has three personas
matching our tiers (architect = Opus max/high, implementer = Sonnet, chore = Haiku). It needs a
GitHub Project v2 and the GitHub MCP plugin. If you use it, mirror tasks to issues with the same
ids and keep `tasks/` as the source of truth. The autopilot above makes it unnecessary.

## Merge policy
See [Autopilot](#autopilot). Runner PRs never change `AGENTS.md`, `CLAUDE.md`, `ops/`, workflows or tolerances.

## Cost controls
One task per run, `--max-turns 150`, concurrency 1, ≤ ~300 changed lines per task, AGENTS.md kept
short, task files self-contained so runners do not read the whole repo.

## Bootstrapping (now)
1. Merge PR 1 (P1a contracts). It changes guarded paths, so it is yours to merge.
2. Do the [one-time setup](#one-time-setup). The dispatcher then starts T-001 (fixtures), T-002
   (SGP4) and the smoothing tasks, and launches P1b (max), P1c, P1d and P4a as their dependencies merge.
3. Check the `needs-human-merge` list every day or two.
