import Foundation
import StarnapCore
import Detection
import Pointing

// Module "Fusion" (not "Identification", which is a StarnapCore type).
// Owner prompts: P2b (catalog labels in view), P3d (confidence + data age), P4b (MAX: CV ↔ catalog association).

/// Fuses provider candidates and CV detections into the labels the user sees.
public protocol IdentificationEngine: Sendable {
    /// Must complete in well under the 100 ms frame budget (target: < 20 ms on A15).
    func identify(candidates: [SkyCandidate], detections: [DetectedObject], pose: CameraPose) -> [Identification]
}

/// Field of view test with uncertainty margin, used to cull candidates before association.
public struct ViewFrustum: Sendable {
    public var pose: CameraPose
    public var margin: SkyAngle
    public init(pose: CameraPose, margin: SkyAngle) {
        self.pose = pose
        self.margin = margin
    }
}
