# Seamless live feed

Status: requirements (2026-12-10, user request: "I need seamless feed"). Owned by P2a (pose
prediction) and P2b (render loop); every prompt that puts something on screen must meet it.

The live view is the product. It must feel like looking through glass: the camera image never
stutters, and labels sit on their objects and glide with them. No jumps, no flicker, no freezes,
even while data is loading, the network is slow, or the CV model is busy.

## Requirements

| # | Requirement | Measured by |
|---|---|---|
| F1 | Camera + overlay render at the display rate: 60 Hz, or 120 Hz on ProMotion devices | Frame pacing on device (Instruments / `CADisplayLink` stats) |
| F2 | Dropped or late frames ≤ 1% over a 60 s session on an A15 device (iPhone 13) | Field test + `XCTOSSignpostMetric` / `MXAnimationMetric` |
| F3 | Overlay work per frame ≤ 4 ms p99 on A15 (rest of the 8.3–16.7 ms is the system's) | Signposts per stage; Linux micro-benchmarks as a proxy |
| F4 | Nothing on the frame path blocks: no network, disk, catalog loading, CV inference or `await` | Code review + a debug assertion that flags work over budget |
| F5 | Labels are drawn **every frame** at their position **predicted for that frame's display time**, from the latest pose and the latest candidate snapshot extrapolated with its angular velocity | Replay continuity tests |
| F6 | Pose is predicted to the display time (`CADisplayLink.targetTimestamp`) from gyro rates, compensating camera-to-display latency | Replay: label-to-object error while rotating at 30°/s |
| F7 | No jumps when new data arrives (new pose fix, new TLE, new ADS-B report, calibration update): the correction is blended over 150–300 ms, unless it exceeds a teleport threshold (then crossfade) | Replay continuity tests |
| F8 | Label screen positions are filtered with a speed-adaptive low-pass (One Euro filter), so a still phone shows still labels and a fast pan has little lag | Jitter and lag tests below |
| F9 | Labels do not flicker: appearing, disappearing, decluttering and identity changes use hysteresis (separate enter/exit thresholds, minimum dwell 0.5 s) and fade in/out over ~150 ms | Flicker test below |
| F10 | Association is stable across frames: a tracked object keeps its label unless the new hypothesis wins by a margin for ≥ 0.5 s | P4b replay tests |
| F11 | Degradation is graceful: under thermal pressure or low power, drop CV rate, label count and constellation lines before frame rate | Device test with thermal state forced |

## Continuity metrics (Linux-testable from sensor-log replays)

Computed on the per-frame screen position of each label, in points, at 60 Hz:
- **Still jitter**: with the replayed phone held still, RMS frame-to-frame label motion ≤ 0.3 pt.
- **Jump**: largest frame-to-frame motion beyond what the pose change explains ≤ 2 pt, including
  frames where new data arrives.
- **Pan lag**: during a 30°/s pan, label trails its object by ≤ 0.5° after the filter settles.
- **Flicker**: no label toggles visibility more than once per second in any replay.

## What CI can and cannot prove
Linux CI proves the math (prediction, extrapolation, filters, hysteresis) on replays. Real frame
pacing needs a device: P2c's field-test protocol includes a 60 s pacing run, and that result is
attached to the PR that claims F1–F3.
