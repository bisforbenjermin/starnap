---
id: P2a
title: Sensor fusion, true-north pointing, and star-alignment calibration
model: opus
effort: max
why_max: >
  Heading error (5–15°) dominates every displayed position. Three device frames (CoreMotion,
  ARKit world, camera) and interface orientation produce sign/axis bugs that look almost right.
  Needs a derivation, an uncertainty model, and a calibration method, not just API calls.
depends_on: [P1b]
guarded: true
---

# P2a: Sensor fusion and pointing

## Context
Read `docs/COORDINATES.md` (section 5 and the quaternion convention), `Sources/Pointing`,
the sensor-replay format from P1a, and `docs/LIMITATIONS.md`.

## Goal
`CameraPose` at display rate with honest uncertainty, and a way to shrink heading error from
~10° to < 0.5° using the sky itself.

## Do
1. Derive camera→ENU from `CMAttitudeReferenceFrame.xTrueNorthZVertical` and from ARKit
   `worldAlignment = .gravityAndHeading`; compare drift, latency and failure modes; choose (or fuse)
   and document why. Handle all interface orientations and front/back camera.
2. Camera model: intrinsics from `ARFrame.camera` (FOV, principal point, lens distortion).
   Implement `SkyProjector` (project/unproject) with round-trip tests.
3. Uncertainty: map `CLHeading.headingAccuracy` and magnetic-disturbance signals to
   `headingUncertainty`; detect interference (field magnitude anomalies) and widen it.
4. **Calibration**: design star/planet/Sun/Moon alignment. Options: user taps a known bright object;
   automatic plate-solving of bright point sources at night; Sun disk in daytime. Estimate a heading
   (and small tilt) offset with a filter; persist it with decay when the device moves far or
   interference changes. Specify math and convergence criteria.
5. Replay tests: record-format fixtures for at least 3 scenarios (calm, near metal, rotating
   between orientations); tests run on Linux.
6. **Self-review**: list the axis/sign mistakes most likely here and the test that catches each.

## Seamless feed (`docs/LIVE_FEED.md`)
7. **Pose prediction (F6)**: expose `pose(at displayTime:)` that predicts the camera pose to the
   display's target timestamp from gyro rates (constant angular velocity over ≤ 50 ms), measure the
   camera-to-display latency, and document the model.
8. **No jumps from calibration (F7)**: heading-offset updates from star alignment are blended over
   150–300 ms, never applied in one frame.

## Acceptance
- Replay: Polaris projects within the stated heading uncertainty in every scenario; after
  calibration within 0.5°.
- Project/unproject round trip < 0.01° across the frame.
- Replay at 30°/s rotation: predicted pose error at display time < 0.2°.
- A calibration update moves labels by ≤ 2 pt per frame (continuity metric in `docs/LIVE_FEED.md`).
- Apple-only code is in `*+Apple.swift`; Linux `swift test` passes.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
