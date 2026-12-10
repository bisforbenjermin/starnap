# ADR 0006: Synchronous frame path fed by latest-value boxes

Status: accepted (2026-12-10)

Context: labels must track the sky with < 100 ms motion-to-photon latency and glide every frame at
60/120 Hz with ≤ 4 ms p99 of our own CPU per frame (docs/LIVE_FEED.md). Inputs arrive at very different rates: camera/pose at 60 Hz, satellites at 10 Hz,
stars at 1 Hz, aircraft every few seconds, detections every Nth frame. Swift 6 strict concurrency
is on.

Options:
1. Frame path `await`s each provider actor for its latest value. Simple, but each suspension can
   be scheduled late behind a provider's work; latency is unbounded.
2. `AsyncStream`s merged into the frame loop. Back-pressure and buffering semantics are easy to
   get wrong; a slow consumer accumulates stale values.
3. Combine / observation on the main actor. Pulls astronomy onto the main thread.
4. **Producers publish whole snapshots into lock-protected latest-value boxes (`LatestValue`); a
   synchronous frame path on one render queue, ticked by `CADisplayLink`, reads them, extrapolates
   to the display time, and hands finished labels to the main actor.**

Decision: option 4. `CandidateSnapshot` carries `epoch` and `validUntil`; candidates carry
`angularVelocity` so the frame path can extrapolate between refreshes. Detections carry the pose
at capture (`PosedDetections`). Stateful frame-path logic (`PoseEstimator`, `IdentificationEngine`)
is a value type with `mutating` methods, owned by the frame path; no locks in the hot loop beyond
the box reads. The previous `PoseProvider` (an `AsyncStream` of poses) is replaced by
`PoseEstimator`, which also makes replay testing direct.

Consequences: bounded per-frame cost and no priority inversion behind I/O. Producers must publish
complete snapshots (no incremental mutation). `LatestValue` is the only `@unchecked Sendable` type
in Core and is covered by a concurrency test. Labels may be up to `validUntil` old, which providers
must size from their refresh rate; extrapolation covers the gap.

Decided by: Claude Opus 5.5, high effort, P1a.
