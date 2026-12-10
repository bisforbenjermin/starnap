# Architecture

Status: draft from planning. Prompt **P1a** owns this document and turns it into a reviewed spec.

## Per-frame pipeline (target < 100 ms end to end, < 20 ms of our own CPU on A15)

```
 sensors ──► Pointing ──► CameraPose ─┐
 (CoreMotion, ARKit,                  │
  CoreLocation, camera)               ▼
                         ┌──── ViewFrustum cull (with heading-uncertainty margin)
 providers (async,       │
 refreshed off-frame):   │
  Catalogs ──────────────┤
  Ephemeris ─────────────┤──► SkyCandidate[] ──► Fusion ──► Identification[] ──► SkyOverlay
  Satellites (SGP4) ─────┤                         ▲                     │         (labels,
  Aircraft (ADS-B) ──────┤                         │                     │          details)
  Sightings (community) ─┘          Detection (CV, every Nth frame)      │
                                                                         ├──► Navigator
                                                                         │    (off-screen arrows,
                                                                         │     search, time scrub)
                                                                         ▼
                                                    user taps "log this" or flags an unknown
                                                                         │
                                                                         ▼
                              Verification: SightingRecord ─► canonical bytes ─► hash chain
                                            ─► device signature ─► Merkle batch ─► anchor (OTS)
                                                                         │
                                                                         ▼ (opt-in)
                              Sightings backend: clustering, first-reporter stamp,
                              corroboration, triangulation ─► open aerial-object database
```

## Layers

See the header of `Package.swift`. L0/L1 are pure Swift and run on Linux CI, so most logic is
testable without a Mac. Apple-specific adapters live in `*+Apple.swift` files behind `canImport`.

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
with data age shown. Aircraft and community sightings need network.
