# CLAUDE.md: rules for every agent working in this repo

You are most likely a Sonnet or Haiku runner executing one task from `tasks/TASKS.md`. The hard
design work was done (or will be done) by Opus in the prompts under `prompts/`. Your job is to
implement exactly one task, prove it with tests, and stop. When in doubt, escalate; do not improvise.

## Read first, in this order
1. This file.
2. Your task file in `tasks/` (it names the prompt section and docs it depends on).
3. Only the docs your task lists. Do not read the whole repo.

## The loop (full version: `.claude/skills/run-next-task/SKILL.md`)
1. `python3 ops/check_tasks.py --next <your tier>` gives the next task (tiers: haiku < sonnet < opus < fable).
   Skip it if an open PR from a `task/<ID>-*` branch exists.
2. Branch `task/<ID>-<slug>` from `main`.
3. Enable the task's disabled spec tests first, watch them fail, then implement.
4. `make verify` must pass.
5. Set `status: done` in the task file (do not commit `tasks/TASKS.md`; main regenerates it), open
   a PR titled `<ID>: <title>` with the **Decision log** filled in. Stop. One task per run.
   The autopilot reviews and merges eligible PRs; see `ops/EXECUTION.md#autopilot`.

## Escalate instead of guessing
Set `status: needs-escalation`, write the reason under `## Escalation` in the task file, open a
draft PR labeled `needs-escalation`, and stop, when any of these is true:
- You failed `make verify` twice on the same task after honest fixes.
- The change would touch a **guarded path** (below).
- A numerical test misses its tolerance and you cannot explain why in one sentence.
- The spec is ambiguous, contradicts a doc, or needs a product decision.
- You need a new dependency, a new data source, or a license judgment.
- The diff would exceed ~400 changed lines of non-test code.
- Anything touching cryptography, keys, signing, privacy or location sharing.

## Guarded paths (Opus-only; never edit as a Sonnet/Haiku runner)
- `Sources/StarnapCore/**` public API (adding a doc comment is fine)
- `Sources/Ephemeris/**` frame transforms and time scales
- `Sources/Pointing/**` sensor fusion and projection math
- `Sources/Verification/**` record schema, canonical encoding, hashing, signing, anchoring
- `Sources/Sightings/**` corroboration formula and triangulation
- `Sources/SensorLog/SensorSample.swift` recorded sensor format (the reader/writer is not guarded)
- `docs/COORDINATES.md`, `docs/VERIFICATION.md`, `docs/PRIVACY.md`, `docs/SENSOR_LOG.md`, `docs/adr/**`
- `CLAUDE.md`, `ops/**`, `.github/workflows/**`
The list is also machine-readable in `ops/guarded-paths.txt`; `ops/check_tasks.py` enforces that
non-Opus tasks do not declare guarded files.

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

## Verifiability of the process
Every PR's **Decision log** lists: the task id, model + effort used, any choice you made that the
spec did not dictate, and what you checked. This is how the project keeps AI-assisted decisions
auditable. Do not omit it.
