import Foundation
import StarnapCore

// Owner prompt: P2a (MAX effort): sensor fusion, true-north alignment, camera model.

/// Where the camera is looking and how much to trust it.
public struct CameraPose: Hashable, Sendable {
    /// Rotation from the camera frame to local ENU (east-north-up, TRUE north).
    public var cameraToENU: Quaternion
    public var horizontalFOV: SkyAngle
    public var verticalFOV: SkyAngle
    /// 1-sigma heading error (the dominant error source on phones; often 5–15°).
    public var headingUncertainty: SkyAngle
    /// 1-sigma tilt error (usually < 1°).
    public var tiltUncertainty: SkyAngle
    public var timestamp: Date

    public init(cameraToENU: Quaternion, horizontalFOV: SkyAngle, verticalFOV: SkyAngle,
                headingUncertainty: SkyAngle, tiltUncertainty: SkyAngle, timestamp: Date) {
        self.cameraToENU = cameraToENU
        self.horizontalFOV = horizontalFOV
        self.verticalFOV = verticalFOV
        self.headingUncertainty = headingUncertainty
        self.tiltUncertainty = tiltUncertainty
        self.timestamp = timestamp
    }
}

/// Streams camera poses. iOS implementation (CoreMotion + ARKit + CoreLocation) lives behind
/// `#if canImport(CoreMotion)`; tests use a replay implementation fed with recorded sensor logs.
public protocol PoseProvider: Sendable {
    func poses() -> AsyncStream<CameraPose>
}

/// Projects sky directions to normalized screen coordinates and back.
public protocol SkyProjector: Sendable {
    /// Returns (x, y) in 0...1 screen space, or nil if behind the camera.
    func project(_ direction: Horizontal, pose: CameraPose) -> (x: Double, y: Double)?
    func unproject(x: Double, y: Double, pose: CameraPose) -> Horizontal
}
