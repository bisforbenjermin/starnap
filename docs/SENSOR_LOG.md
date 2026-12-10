# Sensor log format (version 1)

Status: frozen by P1a (2026-12-10), ADR 0007. Guarded path. Swift types:
`Sources/SensorLog/SensorSample.swift`. Reader/writer: `SensorLogCodec` (task T-004).

A sensor log is a recording of everything the pose pipeline consumes: device motion, ARKit camera
frames, location, compass heading, interface orientation, plus optional ground-truth annotations.
Tests replay logs through the same `PoseEstimator` the app runs live, so pointing math (P2a) and
end-to-end label positions (P2c) are tested on Linux, without a phone.

## File
- Extension `.sensorlog.jsonl`, UTF-8, JSON Lines: one JSON object per line, `\n` after every line.
- Line 1 is the header. Every other line is one sample.
- Writers emit compact JSON with sorted keys. Readers accept any key order and whitespace.
- Dates are RFC 3339 UTC strings with three fractional digits (`2026-12-10T06:00:00.123Z`).
  Readers also accept dates without fractional seconds.
- Angles are `SkyAngle` objects, `{"radians": <number>}`. Vectors are `{"x","y","z"}`.
  Quaternions are `{"w","x","y","z"}`.
- Optional fields are omitted when nil (not written as `null`); readers accept either.
- Keep committed fixtures short (≤ 60 s) and, if needed, downsample motion to 30 Hz.

## Clocks
Apple reports motion and camera timestamps on a monotonic clock (seconds since boot), and location
and heading with wall-clock `Date`s. A log keeps both:
- Every sample has `sensorTime`: seconds on the monotonic sensor clock (for location and heading,
  the sensor-clock time the app received the update).
- The header pairs one sensor-clock reading with UTC: `UTC = recordedAt + (sensorTime −
  sensorTimeAtRecordedAt)`. `timeSource` and `clockOffsetSeconds` say how good that UTC is.
- Samples are in nondecreasing `sensorTime` order. Readers reject a log that goes backwards.

## Header (line 1)

| Field | Type | Meaning |
|---|---|---|
| `format` | string | Always `starnap-sensorlog` |
| `version` | int | `1`. Readers reject versions they do not know |
| `recordedAt` | date | UTC at `sensorTimeAtRecordedAt` |
| `sensorTimeAtRecordedAt` | number | Sensor-clock seconds at the same instant |
| `timeSource` | string | `device-clock`, `ntp` or `gnss` |
| `clockOffsetSeconds` | number? | Measured device clock − true UTC |
| `deviceModel` | string | Hardware identifier, e.g. `iPhone14,2` |
| `osVersion`, `appBuild` | string | For reproducing a run |
| `notes` | string? | Free text (site, conditions) |

## Samples
Each sample line has `"type"` plus the fields of its Swift struct. Values are what the Apple API
reports, in that API's own reference frame, converted only to SI units and `SkyAngle`. **No frame
conversion happens in the recorder**: all of it lives in `Pointing`, where Linux tests cover it.

| `type` | Swift type | Source API | Key fields |
|---|---|---|---|
| `motion` | `MotionSample` | `CMDeviceMotion` | `referenceFrame`, `attitude` (CMQuaternion verbatim), `rotationRateRadiansPerSecond`, `gravityG`, `userAccelerationG`, `magneticFieldMicrotesla`, `magneticFieldAccuracy` (-1…2), `heading` |
| `camera` | `CameraSample` | `ARFrame`, `ARCamera` | `worldAlignment`, `trackingState`, `cameraTransform` (16, column-major, world ← camera), `intrinsics` (9, column-major, pixels), `imageWidthPixels`/`imageHeightPixels` (sensor-native landscape), `exposureDurationSeconds` |
| `location` | `LocationSample` | `CLLocation` | `timestamp`, `latitude`, `longitude`, `ellipsoidalHeightMeters`, `altitudeMSLMeters`, `horizontalAccuracyMeters`, `verticalAccuracyMeters` |
| `heading` | `HeadingSample` | `CLHeading` | `timestamp`, `trueHeading`, `magneticHeading`, `headingAccuracy`, `rawMagnetometerMicrotesla`, `headingOrientation` |
| `orientation` | `OrientationSample` | UI state | `interfaceOrientation` (UIInterfaceOrientation name), `cameraPosition` (`back`/`front`). Written at start and on every change |
| `annotation` | `AnnotationSample` | recorder UI | `kind` (`centered`, `tapped`, `note`), `target` (`SkyObjectID`), `imagePoint`, `note` |

Invalid values that Apple signals with negatives (heading accuracy, vertical accuracy, true heading)
are recorded as omitted fields, not as negative numbers.

## Compatibility
- Unknown sample `type`s are skipped and counted, so an old reader can replay a newer log of the
  same version that only added sample types.
- Any change to an existing field's name, unit or meaning bumps `version`. Old fixtures are then
  converted by a script committed with the change, never edited by hand.

## Example
`Tests/SensorLogTests/Fixtures/minimal.sensorlog.jsonl` has one sample of every type.
