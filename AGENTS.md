# AGENTS.md: how any agent, model or person contributes to Starnap

This file is for every contributor: Claude, Codex, GitHub Copilot, Gemini, Cursor, Aider, a local
model, or a person. Tools that read `AGENTS.md` pick it up automatically; `CLAUDE.md`,
`GEMINI.md` and `.github/copilot-instructions.md` point here. The rules are the same for everyone,
and CI checks every pull request the same way regardless of who or what wrote it.

## The work is cut into self-contained modules
Each task in `tasks/` is one small, test-backed change that a single agent can finish alone:

| Field | Meaning |
|---|---|
| `reads` | The only files you need to read (contracts, docs, fixtures, stubs) |
| `touches` | The only files you may change. CI fails a PR that changes anything else |
| `verify` | The exact command that proves it works. CI runs the full suite too |
| `depends_on` | Tasks that must be merged first |
| `model` | Capability tier needed, named after Claude sizes (table below) |
| `effort` | How much reasoning it needs: low, medium, high, xhigh, max |

Design work (tasks with a `prompt:` field, `P1a` to `P4g`) writes contracts and failing spec tests;
implementation tasks (`T-xxx`) make those tests pass. Public API signatures in the files you touch
are contracts: implement them, do not change them.

### Capability tiers (any provider)
| Tier | Fits | Examples |
|---|---|---|
| `haiku` (small) | Mechanical, fully specified edits | small/fast models: Claude Haiku, GPT mini-class, Gemini Flash, 7–14B local coders |
| `sonnet` (mid) | Implementing against tests that already exist | Claude Sonnet, GPT/Codex, Gemini Pro, Copilot agent, 30B+ local coders |
| `opus` (frontier) | Design, guarded paths, judgment calls | Claude Opus or Fable, other frontier reasoning models |

A stronger model can always take a weaker tier's task. Pick tasks at or below your tier.

## How to pick up a task
1. **Find one**: open issues labeled [`task` + `available`](https://github.com/bisforbenjermin/starnap/issues?q=is%3Aopen+label%3Atask+label%3Aavailable),
   or `python3 ops/task_bundle.py --list`, or `tasks/TASKS.md`.
2. **Claim it**: comment `/claim` on its issue (72-hour hold; `/release` to give it back). The
   Starnap autopilot skips claimed tasks.
3. **Get the context**:
   - Agents with repo access: read this file, then `tasks/<ID>.md`, then only its `reads`.
   - Chat-only models: `python3 ops/task_bundle.py <ID>` prints one self-contained prompt with the
     rules, the task and every file it needs. Paste it, ask for a unified diff, `git apply` it.
4. **Do it test-first**: enable the task's disabled spec tests, watch them fail, implement, run `verify`.
5. **Open a PR** titled `<ID>: <title>` from a branch `task/<ID>-<slug>` (forks welcome). Set
   `status: done` in the task file. Do not commit `tasks/TASKS.md`; main regenerates it. Fill in
   the **Decision log** in the PR template. One task per PR.

## What CI checks on every PR
- **CI**: Linux and macOS build and tests, SwiftLint, task-queue validation.
- **Contribution check** (rules read from main, so a PR cannot relax them):
  - *scope*: only the task's `touches` (plus its task file) changed; small and mid tier tasks
    touch no guarded path; `tasks/TASKS.md` untouched.
  - *tests*: no `@Test` removed; implementation tasks add no `.disabled(` and delete no test file.
  - *log*: the Decision log names the agent/tool, the model and effort (or "human"), and what was verified.
Then: same-repo `task/*` PRs from the autopilot may be merged automatically after a stronger-model
review (`ops/EXECUTION.md#autopilot`). Fork PRs and guarded changes are merged by a maintainer.

## Decision log (required, keeps AI-assisted work auditable)
- **Agent / tool**: e.g. Claude Code, Codex CLI, Copilot coding agent, Gemini CLI, Aider, or "human".
- **Model and effort**: provider and model name, reasoning setting if any.
- **Choices the spec did not dictate**, and alternatives rejected.
- **Sources consulted**: papers, docs, licenses.
- **What I verified**: commands run and their results, numbers. Say what you could not run.
Merged PRs are the audit trail: who (or what) changed what, why, and how it was checked.

## LLM credit (required in every commit)

Every commit with LLM input names each LLM, even when a person refined, edited or committed the result. Add one line per LLM at the end of the commit message, next to any `Co-Authored-By` line the tool adds:

```
LLM-Input: <exact model and version> via <app or tool>; <wrote | refined | reviewed>
```

- Several LLMs means several lines. If the version isn't known, write `version unknown`. Never guess.
- If a `Co-Authored-By` line already gives the exact model, the short name is enough in `LLM-Input`.
- Pull requests carry the same lines. Commits from before 2026-12-24 stay as they are.
- To search: `git log --grep='^LLM-Input:'`
- The Decision log still covers the pull request. Keep the `LLM-Input` lines when squash-merging.

## Escalate instead of guessing
Stop and say why instead of guessing. In a PR: set `status: needs-escalation` in the task file,
write the reason under `## Escalation`, open a **draft** PR, and say so in its description (or
comment on the task issue). Do this when any of these is true:
- You failed `make verify` twice on the same task after honest fixes.
- The change would touch a **guarded path** (below).
- A numerical test misses its tolerance and you cannot explain why in one sentence.
- The spec is ambiguous, contradicts a doc, or needs a product decision.
- You need a new dependency, a new data source, or a license judgment.
- The diff would exceed ~400 changed lines of non-test code.
- Anything touching cryptography, keys, signing, privacy or location sharing.

## Guarded paths (frontier tier only; never edit in a small or mid tier task)
- `Sources/StarnapCore/**` public API (adding a doc comment is fine)
- `Sources/Ephemeris/**` frame transforms and time scales
- `Sources/Pointing/**` sensor fusion and projection math
- `Sources/Verification/**` record schema, canonical encoding, hashing, signing, anchoring
- `Sources/Sightings/**` corroboration formula and triangulation
- `Sources/SensorLog/SensorSample.swift` recorded sensor format (the reader/writer is not guarded)
- `docs/COORDINATES.md`, `docs/VERIFICATION.md`, `docs/PRIVACY.md`, `docs/SENSOR_LOG.md`, `docs/adr/**`
- `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.github/copilot-instructions.md`, `ops/**`, `.github/workflows/**`
The list is also machine-readable in `ops/guarded-paths.txt`; `ops/check_tasks.py` and the
Contribution check enforce it. Changes here always get a maintainer merge.

## Architecture rules
- Layering is in `Package.swift`. Lower layers never import higher ones.
- Pure Swift + Foundation wherever possible, so `swift test` runs on Linux. Apple frameworks
  (ARKit, CoreMotion, CoreLocation, CoreML, CryptoKit, SwiftUI) only behind
  `#if canImport(X)`, in files named `*+Apple.swift`.
- Units: angles are `SkyAngle` (radians inside), distances meters, times `Date` (UTC) or
  `AstroTime`. Never pass bare degrees across a module boundary.
- Azimuth is from TRUE north, clockwise. Magnetic north never leaves `Pointing`.
- Every label carries a `Provenance` with source, data timestamp, calibrated confidence and a
  one-line rationale. No provenance, no label.
- Frame budget: the per-frame path (pose -> cull -> fuse -> layout) must stay under 100 ms total,
  target < 20 ms on A15. Network and catalog loading never run on the frame path.
- Phones never call CelesTrak, Space-Track or ADS-B providers directly; they talk to the Starnap
  backend cache (see `docs/DATA_SOURCES.md`).

## Code and test conventions
- Swift 6 language mode, strict concurrency. Value types, `Sendable`, no singletons.
- Tests use Swift Testing (`import Testing`). A disabled test is a spec: its message says which
  prompt owns it. Never delete a disabled test; enable and satisfy it, or escalate.
- Numerical tests compare against committed fixtures in `Tests/*/Fixtures`, never against values
  you computed with the code under test.
- Never skip, weaken or delete a test to get green. Never loosen a tolerance without Opus sign-off.
- SwiftLint config is `.swiftlint.yml`. Short math names (ra, dec, jd) are fine.

## Licensing (open source, Apache-2.0)
- No GPL/AGPL code in the app. Notably: Stellarium (GPL) code and Ultralytics YOLO (AGPL) are
  off-limits; their *data* or Apache/MIT-licensed alternatives are fine. Ask via escalation if unsure.
- Record every dataset and model with its license in `docs/DATA_SOURCES.md` before using it.
- Never write restricted-license data (e.g. ADS-B Exchange) into the open sightings dataset.
