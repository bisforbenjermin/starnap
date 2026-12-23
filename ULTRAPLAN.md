# Starnap ULTRAPLAN

**Repository:** [bisforbenjermin/starnap](https://github.com/bisforbenjermin/starnap)
· **Purpose:** A starting point for developers and AI agents working on identification accuracy,
latency and long-term device support.

> Read this plan, check the live queue and open pull requests, then tell me which unblocked
> task would most improve Starnap and how you would verify it.

## Where to start

1. Confirm the repository with `git remote get-url origin`. Read [AGENTS.md](AGENTS.md)
   for contribution rules, scope and guarded paths. Check [open pull requests](https://github.com/bisforbenjermin/starnap/pulls)
   before selecting work from the [task queue](tasks/TASKS.md). A ready task may already have an owner.
2. Read the [device roadmap](docs/DEVICE_ROADMAP.md) for the development sequence, hardware
   matrix, failure recovery and release review. Use the [identification guide](docs/IDENTIFICATION_QUALITY.md)
   for uncertainty decisions, replay cases and the PR measurement template.
3. Follow the selected task's dependencies, allowed paths and verification command.
   The [build prompts](prompts/README.md) contain the design briefs.
   This plan does not change the queue, approve a merge or expand a task's scope.

## P1c star catalogue recommendation

**Choose option 3 for development. Evaluate Hipparcos first for release.** This is a
recommendation for maintainer review. No real catalogue is cleared by this plan.
Preserve the ability to distribute the default app and its forks commercially.

- **Build now.** Use deterministic, invented stars in the [builder](Tools/catalog-builder/README.md),
  binary format, spatial index and Swift reader. Keep synthetic outputs test-only.
  Exercise the P2b overlay with fixtures. Real star labels and field accuracy claims wait
  for cleared data. Leave P1c open until its actual acceptance criteria are met.
- **Prefer Hipparcos if cleared.** It fits the existing `hip:` identifiers. Use a
  source-specific importer and retain the source ID, reference epoch, proper motion,
  magnitude and uncertainty. Never relabel Yale HR numbers as Hipparcos IDs. A different
  namespace requires a separately reviewed identity design.
- **Measure before choosing.** Compare sky coverage, missing bright stars, present-day
  angular errors against independent references, installed size, peak memory and p99
  field-of-view query time on the same device. Include high proper motion, magnitude
  boundaries, both poles and the 0°/360° seam. Run the same queries against a full scan.
  Require byte-identical builds from pinned inputs and test missing or corrupt bundles.
- **Keep uncertainty visible.** If the bundle is unavailable, say “Star catalogue
  unavailable.” A missing match in an incomplete catalogue cannot justify an unidentified
  alert. Keep unrelated providers running.

Before bundling real stars, follow the [source review](docs/DATA_SOURCES.md#star-catalogue-release-review).
If only noncommercial rights are available, take a separate optional distribution proposal
to the maintainer. Keep it out of default builds pending review.

## What to optimize

**Accurate claims.** Track a light while its name remains uncertain. Distinguish a catalog
prediction, a camera match, a class-only observation and a persistent unexplained track.
When coverage is missing or two flights fit, explain the limitation. Show the source age,
credible alternatives and what new evidence could change the answer. Never treat elapsed
time alone as proof that an object is unexplained. Keep sharing explicit and per sighting
under the [privacy principles](docs/PRIVACY.md).

**Responsive motion.** Compare observations at capture time and project to display time.
Keep network, storage and inference off the frame path. The [live feed requirements](docs/LIVE_FEED.md)
target ≤4 ms p99 overlay CPU on A15, <100 ms motion to photon and ≤1% dropped or late
frames over 60 seconds. The [architecture](docs/ARCHITECTURE.md) allocates 1 ms p99 to
association. These are targets. Report physical measurements separately from synthetic tests.

**Durable device support.** Reuse portable Swift logic. Validate older eligible phones,
high-refresh displays, accessibility settings, low power, thermal pressure and offline
recovery. Record untested combinations. A successful simulator build cannot establish
physical sensor accuracy or tablet support.

## First reproducible check

From the repository root on a checkout containing this plan, run:

```sh
swift test --filter CrossingReplayTests
make verify
```

The [crossing tests](Tests/FusionTests/CrossingReplayTests.swift) exercise both candidates at
true north, report expiry, recovery and consistency across 60 Hz, 120 Hz and irregular
display times. Camera association, confidence calibration and optical latency still need
separate evidence. Check whether SwiftLint actually ran.

## Handoff for the next agent

Record the base commit, task ID, fixture, observed failure, smallest proposed change,
before-and-after timings and error rates, device coverage, unresolved uncertainty and
rollback condition. Include false matches, missed tracks and abstentions together.
Link the PR and leave one concrete next experiment. Keep volatile status in GitHub issues
and the generated queue so this entry point remains useful across releases.
