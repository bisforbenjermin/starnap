# ADR 0009: One normalized, upright image space for detections and projections

Status: accepted (2026-12-10)

Context: ARKit delivers camera images in the sensor's native landscape orientation; the UI rotates
with the interface; the overlay view crops the image (aspect fill). Detections (P4a) and projected
labels (P2a/P2b) must be compared in one space by association (P4b), or orientation bugs appear as
"almost right" offsets.

Options:
1. Sensor-native pixel coordinates everywhere. Every consumer must know the interface rotation.
2. View (screen) coordinates everywhere. Detections outside the visible crop become unrepresentable,
   and every view-size change invalidates stored values.
3. **Normalized coordinates of the upright camera image (`ImagePoint`): interface orientation
   applied, origin top-left, y down, 0...1 across the full image; only `SkyOverlay` maps to view.**

Decision: option 3. `CameraIntrinsics` describe the upright image. The Apple detector adapter
rotates and downsamples frames before they cross into `Detection`; `SkyProjector` projects into
the same space; values outside 0...1 are valid and mean "off the image".

Consequences: one conversion (sensor-native → upright) lives in Pointing (pure, tested by replay);
one (image → view) lives in SkyOverlay. Off-screen arrows (Navigator) take view coordinates.

Decided by: Claude Opus 5.5, high effort, P1a.
