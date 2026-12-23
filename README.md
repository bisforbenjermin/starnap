# Starnap

**[Starnap ULTRAPLAN](ULTRAPLAN.md)** · Start here for identification quality, latency, device validation and agent handoff.

Point your iPhone at the sky, day or night, and see what is actually there: stars, planets, the
Moon and Sun, satellites and the ISS, aircraft, and honest, confidence-scored flags for things no
catalog explains. Every identification records *why* it was made, and can be hashed, signed and
timestamped so anyone can check it later.

> **Status:** scaffolding. No app features are implemented yet. The build plan lives in
> [`prompts/`](prompts/README.md) and the work queue in [`tasks/TASKS.md`](tasks/TASKS.md).

For the proposed development sequence, device coverage and release checks, see the
[device roadmap](docs/DEVICE_ROADMAP.md). The [identification guide](docs/IDENTIFICATION_QUALITY.md)
explains how to evaluate uncertain observations, false matches and latency together.

## What it will do

| In view | How it is identified | Typical confidence |
|---|---|---|
| Stars, constellations | Bundled Hipparcos/Gaia subset, on-device transforms | Very high (once pointing is calibrated) |
| Sun, Moon, planets | On-device ephemeris (JPL-derived) | Very high |
| Satellites, ISS, rocket bodies | CelesTrak OMM elements, on-device SGP4 | High for bright, recently updated objects |
| Aircraft | ADS-B via a backend proxy (OpenSky / others) | High when transponding; none when not |
| Birds, drones, balloons, unknown lights | On-device CV (Core ML) + association with the above | Show calibrated confidence when available, otherwise mark uncalibrated |
| Things **not** in view | Off-screen arrows, search, time scrub | Same as above |

Unidentified objects can be shared as **sightings**. The first report gets a tamper-evident
first-reporter stamp; its validity rises as other people independently report the same object from
different places, and their bearings are triangulated into an estimated position. Sightings seed an
**open, up-to-date database of aerial objects** with a public API and bulk export.

## What it will not do

Starnap cannot identify everything without doubt. Phone compasses are often off by 5–15°, aircraft
without transponders are invisible to ADS-B, small or dim satellites are below what a phone camera
sees, and CV models misclassify. The app's job is instant catalog labels plus calibrated,
explained confidence for everything else. See [`docs/LIMITATIONS.md`](docs/LIMITATIONS.md).

## Repository layout

```
Package.swift            SwiftPM package (StarnapKit): all logic, testable on Linux where possible
Sources/
  StarnapCore/           shared value types: angles, coordinates, provenance, identifications
  Ephemeris/             time scales, frame transforms, sun/moon/planets
  Catalogs/              star catalog storage + spatial queries
  Satellites/            OMM element sets, SGP4, visibility
  Aircraft/              ADS-B ingestion, dead reckoning
  SkyConditions/         twilight, moon glare, cloud cover, limiting magnitude
  SensorLog/             recorded sensor streams for replay tests (docs/SENSOR_LOG.md)
  Pointing/              sensor fusion, camera pose, sky <-> screen projection
  Detection/             on-device CV (Core ML) wrapper
  Fusion/                merges candidates + detections into identifications
  Navigator/             off-screen indicators, search, investigation
  Verification/          canonical records, hash chain, signatures, anchoring
  Sightings/             first-reporter stamps, corroboration, triangulation, open dataset
  SkyOverlay/            ARKit/SwiftUI rendering (Apple-only, behind canImport)
App/                     iOS app target (generated with XcodeGen from project.yml)
Tests/                   Swift Testing suites; disabled tests are executable specs
Tools/                   offline catalog builder, reference fixture generator
docs/                    architecture, coordinates, data sources, verification, privacy, ADRs
prompts/                 the 4-step build plan, as prompts for Claude (Opus, high effort)
tasks/                   the work queue the agent loop pulls from
ops/                     how a cheaper model executes the plan perpetually
```

## Build

```bash
make verify          # swift build + swift test + lint + task-queue check
make xcode           # generate Starnap.xcodeproj (needs xcodegen), then open in Xcode
```

Requires Xcode 16+ / Swift 6 for the app. The pure-Swift modules also build with a Linux Swift 6 toolchain.

## Contribute with any AI agent or by hand

Work is split into small, self-contained tasks that any agent (Claude, Codex, Copilot, Gemini,
a local model) or person can pick up from GitHub: find an issue labeled
[`task` + `available`](https://github.com/bisforbenjermin/starnap/issues?q=is%3Aopen+label%3Atask+label%3Aavailable),
comment `/claim`, and follow [`AGENTS.md`](AGENTS.md). Chat-only models can work from
`python3 ops/task_bundle.py <ID>`, which prints one self-contained prompt. Every PR is checked
the same way, whoever wrote it.

## How this repo is built

The plan was written by a strong model and is executed by cheaper ones. Design-heavy steps
(coordinate math, sensor fusion, verification formats, triangulation) are flagged for Opus at
**max** effort; everything they produce is turned into small, test-backed tasks that Sonnet or Haiku
can carry out. Every AI-assisted decision is logged in the PR that made it. Once set up, an
autopilot picks up the next task after every merge and merges low-risk PRs after CI and a review
by a stronger model; design-critical changes wait for a human. See
[`ops/EXECUTION.md`](ops/EXECUTION.md).

## License

[Apache-2.0](LICENSE). Third-party data keeps its own terms; see [`docs/DATA_SOURCES.md`](docs/DATA_SOURCES.md).
