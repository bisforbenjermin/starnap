# Architecture

Status: **reviewed spec (P1a, 2026-12-10)**. The contracts below are frozen: later prompts and tasks
build against them in parallel. Changing a `StarnapCore` type or a module protocol needs an
Opus-tier task and, where there were real alternatives, an ADR. Decisions: ADRs 0005–0009.

## Modules and layers

Layering is enforced by `Package.swift`: lower layers never import higher ones.

| Layer | Module | Owns | Owner prompts | Guarded |
|---|---|---|---|---|
| L0 | `StarnapCore` | Units, coordinates, ids, provenance, candidates, identifications, snapshots | P1a | yes |
| L1 | `Ephemeris` | Time scales, frame transforms, Sun/Moon/planets | P1b | yes |
| L1 | `Catalogs` | Bundled star/deep-sky catalogs and spatial queries | P1c, P2b | |
| L1 | `Satellites` | OMM element sets, SGP4, visibility | P3a, P3b | |
| L1 | `Aircraft` | ADS-B states from the backend proxy, dead reckoning | P3c | |
| L1 | `SkyConditions` | Twilight, Moon glare, weather, limiting magnitude | P2b, P3d | |
| L1 | `Verification` | Sighting records, canonical encoding, hash chain, anchoring | P4c | yes |
| L1 | `SensorLog` | Recorded sensor streams for replay tests (format: [SENSOR_LOG.md](SENSOR_LOG.md)) | P1a, P2a | types file |
| L2 | `Pointing` | Sensor fusion → `CameraPose`, camera model, projection | P2a | yes |
| L2 | `Detection` | Camera detectors, detection scheduling | P4a | |
| L2 | `Fusion` | Snapshot merging, extrapolation, culling, association, confidence | P2b, P3d, P4b | |
| L2 | `Navigator` | Off-screen arrows, search, time scrub | P2d | |
| L2 | `Sightings` | Clustering, first-reporter stamps, corroboration, triangulation | P4d, P4e | yes |
| L3 | `SkyOverlay` | ARKit/SwiftUI rendering (Apple only) | P2b, P3d | |

L0/L1 and most of L2 are pure Swift + Foundation and are tested on Linux. Apple frameworks appear
only in `*+Apple.swift` files behind `#if canImport(...)`, and those files only copy data in and out.

## Shared contracts (StarnapCore)

### Units and spaces
- Angles are `SkyAngle` (radians inside). Distances meters, speeds m/s, times `Date` (UTC) or
  `AstroTime`. Field names carry the unit when it is not one of these (`...MasPerYear`, `...G`).
- `Horizontal`: topocentric azimuth from TRUE north, clockwise; altitude above the horizon;
  `refracted` says whether refraction was applied.
- `ImagePoint`: normalized coordinates of the **upright** camera image (interface orientation
  applied), origin top-left, x right, y down. Detections and projections share this space.
  `SkyOverlay` alone maps it to view coordinates (aspect-fill crop). ADR 0009.
- `AngularVelocity`: tangent-plane rates at the object's position, `dAz/dt·cos(alt)` and
  `dAlt/dt`, radians per second (finite at the zenith).
- `CatalogAstrometry`: ICRS position at an epoch, proper motion, parallax. Catalogs stores it and
  Ephemeris transforms it, so neither imports the other.

### Object ids
`SkyObjectID` is `"<namespace>:<value>"`, validated so that one object has exactly one spelling.
JSON encodes it as that string. ADR 0005.

| Namespace | Value | Example | Assigned by |
|---|---|---|---|
| `hip` | Hipparcos number, decimal, no leading zeros | `hip:11767` | catalog build (P1c) |
| `body` | Lowercase body name (`SolarSystemBody` raw values) | `body:jupiter` | Ephemeris |
| `dso` | `m`, `ngc` or `ic` + number, lowercase, one canonical id per object | `dso:m31` | catalog build (P1c) |
| `con` | IAU 3-letter abbreviation, IAU capitalization | `con:UMa` | catalog build |
| `norad` | Satellite catalog number, decimal, **may exceed 99999** (Alpha-5 converted at ingest) | `norad:25544` | backend bundle |
| `icao` | 24-bit address, 6 lowercase hex, `~` prefix for non-ICAO addresses | `icao:a1b2c3` | backend proxy |
| `cv` | Camera track, lowercase UUID | `cv:6f1c…` | tracker (P4b) |
| `sighting` | Community cluster, lowercase UUID | `sighting:6f1c…` | backend (P4d) |
| `record` | Signed sighting record, 64 lowercase hex of its hash | `record:ab12…` | Verification (P4c) |

New namespaces need an ADR (the open database depends on them).

### Evidence and confidence (ADR 0008)
- Every `SkyCandidate` carries one `Provenance`; every `Identification` carries all of them in
  `evidence`. No provenance, no label.
- A `Provenance` makes one claim: *"an object that is `subject` is at the reported position"*
  (for vision: *"a real object of this class is there"*). `confidence` is the probability that the
  claim is true **given this evidence alone**.
- It is a calibrated probability only when `calibration` names the calibration that makes it so
  (P3d per-source formulas, P4b reliability fitting); otherwise the UI shows "uncalibrated".
- `Identification.confidence` is the probability that the label (`id` + `kind`) is right for the
  object at `position`, given all evidence. P4b owns the combination rule and must model dependence:
  raw confidences are never multiplied. `.aiReasoning` never raises it; `.communityReport` raises
  "something was there", not identity.
- `Identification.status`: `predicted` (computed only), `matched` (camera track ↔ known object),
  `classified` (camera track explained only by its vision class, e.g. a bird), `unidentified`
  (nothing known explains it). `alternatives` holds runner-up explanations for "why not X?".
- `Provenance.license` carries the data license; nil means "not redistributable" for the open
  database (P4g filters on it).

## Per-frame data flow

```
 sensors (CoreMotion, ARKit, CoreLocation)                     ┌─ off the frame path ──────────────┐
   │ copied verbatim into SensorSample (*+Apple.swift)          │ providers (one actor each):        │
   ▼                                                            │  stars, planets/Sun/Moon,          │
 PoseEstimator (P2a) ──► CameraPose                             │  satellites (SGP4), aircraft,      │
   │   (same code replays recorded SensorLogs on Linux)          │  community sightings               │
   │                                                            │   └► LatestValue<CandidateSnapshot>│
   │                                                            │ SkyConditions                      │
   │                                                            │   └► LatestValue<SkySnapshot>      │
   │                                                            │ Detection actor (every Nth frame)  │
   │                                                            │   └► LatestValue<PosedDetections>  │
   ▼                                                            └──────────────┬─────────────────────┘
 ┌─ frame path: render queue ticked by CADisplayLink (60/120 Hz), synchronous ─┴─────────────────────┐
 │ pose(at: display time) ─► read boxes ─► SnapshotMerger (drop stale, dedupe, extrapolate to display     │
 │ time) ─► ViewFrustum cull (margin ≈ 2–3σ heading) ─► IdentificationEngine (associate, track, confidence)│
 │ ─► SkyProjector ─► One Euro smoothing + visibility hysteresis ─► declutter ─► [OverlayLabel] + arrows    │
 └──────────────────────────────────────────────────────────────────────────┬──────────────────────────┘
                                                                            ▼
                                        main actor: SkyOverlay draws (rendering only)
                                                                            │ user logs / flags
                                                                            ▼
                     Verification actor: SightingRecord ─► canonical bytes ─► hash chain ─► signature
                                         ─► Merkle batch ─► anchor (OpenTimestamps)
                                                                            │ opt-in
                                                                            ▼
                     Backend: clustering, first-reporter stamp, corroboration, triangulation
                              ─► open aerial-object database
```

## Threading model (ADR 0006)

| Where | What runs there | Rules |
|---|---|---|
| **Sensor intake**: ARSession delegate queue, CoreMotion/CoreLocation handler queues | Copy each update into a `SensorSample` and hand it to the frame path | No math beyond copying. |
| **Frame path**: one serial render queue, ticked by `CADisplayLink` at the display rate (60/120 Hz, docs/LIVE_FEED.md) | Pose prediction to the display time, snapshot merge + extrapolation, culling, association/tracking, projection, smoothing, hysteresis, layout | Synchronous. Never `await`, never do I/O, never wait on another actor. Reads inputs from `LatestValue` boxes (a lock held for a copy). Owns the stateful `PoseEstimator` and `IdentificationEngine` values. |
| **Provider actors** (one per source) | Catalog queries + transforms, SGP4, aircraft polling + dead reckoning, community fetch, sky conditions | Refresh on their own timers (cadences below); publish a whole `CandidateSnapshot` per refresh; never touch UI. |
| **Detection actor** | Detector inference | One inference in flight; frames arriving while busy are dropped (`DetectionScheduler`); results carry the pose at capture. |
| **Main actor** | SwiftUI / Metal drawing, gestures | Receives `[OverlayLabel]` per frame; computes nothing astronomical. |
| **Verification actor** | Record building, hashing, signing, anchoring queue | Only on user action; may do I/O. |

Why latest-value boxes instead of `AsyncStream` or `await actor.value`: the frame path must finish
within a display frame, and a suspension point can be scheduled arbitrarily late; a box read is
bounded and never blocks behind a slow producer. Producers that fall behind just leave an older
snapshot, which the frame path extrapolates or, past `validUntil`, ignores.

### Provider cadences

| Provider | Refresh | `validUntil` | Moves on screen between refreshes? |
|---|---|---|---|
| Stars, deep sky (P2b) | 1 Hz | +2 s | No (< 15″/s); `angularVelocity` may be nil |
| Sun, Moon, planets (P2b) | 1 Hz | +2 s | Moon ~0.5″/s relative to stars; nil allowed |
| Satellites near the view (P3a) | 10 Hz | +0.3 s | Yes: `angularVelocity` required (ISS up to ~1°/s) |
| Other satellites above horizon (P3a) | 0.2 Hz | +10 s | Yes: required |
| Aircraft (P3c) | poll every ~5 s, publish at 2 Hz after dead reckoning | +1 s | Yes: required |
| Community sightings (P4d) | 60 s | +5 min | Static markers |
| Sky conditions | 1/min (weather 15–30 min) | n/a | n/a |
| Detection (P4a) | every Nth frame (N = 3 at 60 fps to start) | n/a | carries its own capture pose |

## Latency budget

Two budgets apply. The seamless-feed requirements in [LIVE_FEED.md](LIVE_FEED.md) are the binding
ones: the frame path runs every displayed frame at 60 or 120 Hz and its CPU work is **≤ 4 ms p99 on
an A15** (F3). Motion-to-photon must stay **< 100 ms**, and the pose is predicted to the display
time (F6), so the latency that remains visible is only the prediction error.

### Per displayed frame (frame path, A15, p99)

| # | Stage | Budget (ms) |
|---|---|---|
| 1 | `pose(at: displayTime)`: latest pose + gyro prediction (P2a) | 0.2 |
| 2 | Read boxes; merge snapshots when a box changed (≤ 10 Hz); extrapolate in-view candidates to the display time | 0.8 |
| 3 | View-frustum cull with heading margin | 0.4 |
| 4 | Association and track update (P4b; heavy work only on frames that bring new detections) | 1.0 |
| 5 | Projection, One Euro smoothing (F8), visibility hysteresis (F9) | 0.6 |
| 6 | Declutter and label layout | 0.5 |
| 7 | Hand-off to the main actor and draw encoding | 0.5 |
| | **Total** | **4.0** |

Linux CI benchmarks are a proxy for these numbers; the device trace attached to P2b's PR is the proof.

### Motion to photon (60 Hz worst case)

| Stage | ms |
|---|---|
| Camera exposure + ARKit frame delivery | 17 |
| Frame path (above) | 4 |
| Compositor + display scan-out (≈ 2 frames; ≈ 17 ms at 120 Hz) | 33 |
| **Total** | **54** (< 100) |

Detection is not in this path: its ≤ 15 ms inference runs on the detection actor, and its results
reach labels one to three frames later, already corrected for motion by their capture pose. Network
and catalog loading never run here. New data (a new pose fix, element set, ADS-B report or
calibration) is blended in over 150–300 ms rather than applied in one frame (F7).

## Sensor replay

All pose math is tested on Linux by replaying recorded sensor streams. The format (JSON Lines,
raw Apple frames, SI units, one monotonic clock mapped to UTC in the header) is specified in
[SENSOR_LOG.md](SENSOR_LOG.md) and decided in ADR 0007. The live app and the tests feed the same
`SensorSample`s into the same `PoseEstimator`.

## Backend (decided in P1d)

The phone must not call rate-limited upstreams directly. A small backend:
1. Pulls CelesTrak/Space-Track OMM on their schedules and serves a compact, signed bundle.
2. Proxies ADS-B per region with caching, tracking each field's source license.
3. Accepts opt-in sighting submissions, clusters them, computes stamps, corroboration and
   triangulated fixes, and publishes the open dataset (API + bulk export).
4. Batches record hashes into Merkle trees and anchors roots with OpenTimestamps.

The backend has no special trust: every claim it publishes is re-verifiable from signed records and
public anchors.

## Offline behavior

Stars, planets, Sun and Moon work fully offline. Satellites work offline from the last bundle,
with data age shown and uncertainty growing with element age. Aircraft and community sightings
need network; their providers publish nothing (not stale data) when offline.
