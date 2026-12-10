# ADR 0007: Sensor replay format: JSON Lines of raw Apple values

Status: accepted (2026-12-10)

Context: P2a's sensor fusion and P2c's end-to-end tests must run on Linux CI from recordings of
real phone sessions. The most likely bugs are frame/axis/sign mistakes in converting CoreMotion,
ARKit and CoreLocation outputs to ENU.

Options for content:
1. Record our own processed `CameraPose`s. Useless for testing the conversion that produces them.
2. **Record what the APIs report, in their own frames, converted only to SI units and `SkyAngle`;
   do every frame conversion in pure Swift.**

Options for encoding:
1. **JSON Lines** (one object per line): readable, diffable, streamable, Foundation-only on Linux.
2. Protobuf / FlatBuffers: smaller and faster, but adds a code generator and dependency.
3. CSV per stream: compact but loses nesting (matrices, optional fields) and needs one file per stream.
4. Apple's ARKit session recordings (.mov via Reality Composer): replay only on Apple hardware.

Decision: content option 2, encoding option 1, specified in docs/SENSOR_LOG.md (version 1).
One monotonic sensor clock for all samples, mapped to UTC by the header. Unknown sample types are
skipped so new recorders stay replayable.

Consequences: fixtures are larger (keep them ≤ 60 s, downsample motion if needed). The Apple
adapters are trivial copies, and the conversion math is fully testable. Format changes bump the
version and ship a conversion script.

Decided by: Claude Opus 5.5, high effort, P1a.
