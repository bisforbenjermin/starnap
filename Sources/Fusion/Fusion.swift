import Foundation
import StarnapCore
import Detection
import Pointing
import SkyConditions

// Module "Fusion" (not "Identification", which is a StarnapCore type).
// Owner prompts: P2b (catalog labels in view), P3d (confidence + data age), P4b (MAX: CV ↔ catalog association).
//
// Threading: everything in this module runs ON the frame path (the render queue ticked by
// CADisplayLink at 60/120 Hz), synchronously, once per displayed frame. No `await`, no I/O, no locks
// other than `LatestValue` reads. Budget per stage: docs/ARCHITECTURE.md ("Latency budget");
// smoothness requirements: docs/LIVE_FEED.md.

/// Detections from one camera frame, with the pose at THAT frame's capture time. The detector
/// finishes a few frames later; converting boxes to sky directions with the current pose instead
/// would smear every detection by the phone's motion in between.
public struct PosedDetections: Hashable, Sendable {
    public var pose: CameraPose
    public var detections: [DetectedObject]

    public init(pose: CameraPose, detections: [DetectedObject]) {
        self.pose = pose
        self.detections = detections
    }
}

/// Everything the frame path has at one displayed frame. Built by reading `LatestValue` boxes.
public struct FrameInput: Sendable {
    /// Display time the labels are computed for: the display link's target timestamp (F5, F6).
    public var time: Date
    /// Pose predicted to `time` (`PoseEstimator.pose(at:)`).
    public var pose: CameraPose
    public var observer: Observer
    /// Latest snapshot from each provider; stale ones are dropped by `SnapshotMerger`.
    public var snapshots: [CandidateSnapshot]
    /// Latest detector output, if any arrived since the last frame (nil otherwise).
    public var detections: PosedDetections?
    /// Latest sky conditions (twilight, limiting magnitude), nil until first computed.
    public var conditions: SkySnapshot?

    public init(time: Date, pose: CameraPose, observer: Observer, snapshots: [CandidateSnapshot],
                detections: PosedDetections?, conditions: SkySnapshot?) {
        self.time = time
        self.pose = pose
        self.observer = observer
        self.snapshots = snapshots
        self.detections = detections
        self.conditions = conditions
    }
}

/// Fuses provider candidates and CV detections into the labels the user sees.
/// Stateful (it keeps tracks across frames, P4b), hence `mutating`; owned by the frame-path queue.
public protocol IdentificationEngine: Sendable {
    /// Stage budget: 1 ms p99 on an A15 (the whole frame path gets 4 ms, F3 in docs/LIVE_FEED.md).
    /// Label identity must be stable across frames (F10). Returns labels in view plus off-screen
    /// targets the Navigator asked for; every result carries non-empty `evidence`.
    mutating func identify(_ input: FrameInput) -> [Identification]
}

/// Field of view test with uncertainty margin, used to cull candidates before association.
/// The margin is typically 2–3 × the pose's 1-sigma heading uncertainty, so a label that is really
/// in view is not culled because the compass is off (P2b implements `contains`).
public struct ViewFrustum: Sendable {
    public var pose: CameraPose
    public var margin: SkyAngle
    public init(pose: CameraPose, margin: SkyAngle) {
        self.pose = pose
        self.margin = margin
    }
}
