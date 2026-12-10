import Foundation
import StarnapCore
import SensorLog

// Owner prompt: P2a (MAX effort): sensor fusion, true-north alignment, camera model.
//
// Threading: `PoseEstimator` is a value-type state machine owned by the frame-path render queue
// (ticked by CADisplayLink, docs/LIVE_FEED.md). Live sensors and recorded sensor logs feed it the same `SensorSample`s,
// so every line of fusion math runs in Linux tests (docs/SENSOR_LOG.md). Apple adapters only copy
// fields from CoreMotion / ARKit / CoreLocation into `SensorSample` (files named `*+Apple.swift`).

/// Pinhole camera intrinsics of the UPRIGHT image (interface orientation applied; see `ImagePoint`).
/// Pixels, origin at the top-left of the image, x right, y down. Lens distortion is P2a's call
/// (ARKit reports intrinsics for an undistorted image).
public struct CameraIntrinsics: Hashable, Sendable, Codable {
    public var focalLengthXPixels: Double
    public var focalLengthYPixels: Double
    public var principalPointXPixels: Double
    public var principalPointYPixels: Double
    public var imageWidthPixels: Int
    public var imageHeightPixels: Int

    public init(focalLengthXPixels: Double, focalLengthYPixels: Double, principalPointXPixels: Double,
                principalPointYPixels: Double, imageWidthPixels: Int, imageHeightPixels: Int) {
        self.focalLengthXPixels = focalLengthXPixels
        self.focalLengthYPixels = focalLengthYPixels
        self.principalPointXPixels = principalPointXPixels
        self.principalPointYPixels = principalPointYPixels
        self.imageWidthPixels = imageWidthPixels
        self.imageHeightPixels = imageHeightPixels
    }

    /// Full horizontal field of view for a centered principal point: 2·atan(width / 2fx).
    public var horizontalFOV: SkyAngle {
        SkyAngle(radians: 2 * atan(Double(imageWidthPixels) / (2 * focalLengthXPixels)))
    }

    /// Full vertical field of view for a centered principal point: 2·atan(height / 2fy).
    public var verticalFOV: SkyAngle {
        SkyAngle(radians: 2 * atan(Double(imageHeightPixels) / (2 * focalLengthYPixels)))
    }
}

/// Where the heading in a pose came from; drives the "calibrated" badge and is logged in records.
public enum HeadingReference: String, Sendable, Codable, CaseIterable {
    /// Magnetometer-derived true heading (CoreMotion/CoreLocation): typically 5–15° 1-sigma.
    case compass
    /// Corrected by aligning to known sky objects (P2a calibration): target < 0.5°.
    case skyAligned
    /// Arbitrary-heading frame (e.g. no magnetometer); azimuths are meaningless.
    case unknown
}

/// Where the camera is looking and how much to trust it.
public struct CameraPose: Hashable, Sendable, Codable {
    /// Rotation from the camera frame to local ENU (east-north-up, TRUE north). Camera-frame axes
    /// and the quaternion convention are defined in docs/COORDINATES.md section 5 (P1b).
    public var cameraToENU: Quaternion
    public var intrinsics: CameraIntrinsics
    /// 1-sigma heading error (the dominant error source on phones; often 5–15°).
    public var headingUncertainty: SkyAngle
    /// 1-sigma tilt error (usually < 1°).
    public var tiltUncertainty: SkyAngle
    public var headingReference: HeadingReference
    /// Capture time of the camera frame this pose belongs to (UTC).
    public var timestamp: Date

    public init(cameraToENU: Quaternion, intrinsics: CameraIntrinsics, headingUncertainty: SkyAngle,
                tiltUncertainty: SkyAngle, headingReference: HeadingReference, timestamp: Date) {
        self.cameraToENU = cameraToENU
        self.intrinsics = intrinsics
        self.headingUncertainty = headingUncertainty
        self.tiltUncertainty = tiltUncertainty
        self.headingReference = headingReference
        self.timestamp = timestamp
    }

    public var horizontalFOV: SkyAngle { intrinsics.horizontalFOV }
    public var verticalFOV: SkyAngle { intrinsics.verticalFOV }
}

/// Turns a stream of sensor samples into camera poses. Implemented by P2a.
///
/// Threading: not shared; owned by the frame-path render queue (live) or a test (replay). `mutating`
/// methods keep it a plain value with no locks. Budget: ≤ 0.2 ms per displayed frame on an A15.
public protocol PoseEstimator: Sendable {
    /// Feed samples in nondecreasing `sensorTime` order (live or from a recorded `SensorLog`).
    mutating func ingest(_ sample: SensorSample)
    /// The pose for the most recent camera sample, or nil until enough data has arrived
    /// (a camera sample, a heading or true-north attitude, and a location).
    func currentPose() -> CameraPose?
    /// The pose predicted to `displayTime` (the display link's target timestamp, F6 in
    /// docs/LIVE_FEED.md) from the latest pose and gyro rates; nil when `currentPose()` is nil.
    /// The returned pose's `timestamp` equals `displayTime`. P2a defines the prediction model.
    func pose(at displayTime: Date) -> CameraPose?
}

/// Projects sky directions into the upright camera image and back.
/// Pure and synchronous; called on the frame path for every label (budget in docs/ARCHITECTURE.md).
public protocol SkyProjector: Sendable {
    /// Normalized image point for `direction`, or nil when it is behind the camera. Pass apparent
    /// (refracted) directions: the camera sees refracted light. Points outside 0...1 are in front of
    /// the camera but off the image (used for off-screen arrows).
    func project(_ direction: Horizontal, pose: CameraPose) -> ImagePoint?
    /// The apparent direction through `point` (what the camera sees, so `refracted == true`).
    func unproject(_ point: ImagePoint, pose: CameraPose) -> Horizontal
}
