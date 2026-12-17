import Foundation

/// Decides which camera frames go to the detector: every `everyNthFrame`-th frame, and only while no
/// inference is in flight. A frame that arrives while busy is dropped (never queued), so detection
/// can never back up the frame path.
///
/// Rules (frozen by the spec tests):
/// 1. The first frame seen is submitted.
/// 2. Afterwards a frame is submitted when no inference is in flight AND at least `everyNthFrame`
///    frames have passed since the last submitted frame (frame indices, not wall time).
/// 3. `detectorDidFinish()` clears the in-flight flag; a late finish never submits anything by itself.
public struct DetectionScheduler: Sendable {
    /// ≥ 1. 1 means "every frame the detector can keep up with".
    public let everyNthFrame: Int
    private var lastSubmittedFrame: Int?

    public init(everyNthFrame: Int) {
        precondition(everyNthFrame >= 1, "everyNthFrame must be at least 1")
        self.everyNthFrame = everyNthFrame
    }

    /// Call once per camera frame, in order, with a frame counter that increases by one per frame.
    /// Returns true when this frame should be sent to the detector (and marks the detector busy).
    public mutating func shouldSubmit(frameIndex: Int) -> Bool {
        guard !isBusy else { return false }
        if let lastSubmittedFrame, frameIndex - lastSubmittedFrame < everyNthFrame {
            return false
        }
        lastSubmittedFrame = frameIndex
        isBusy = true
        return true
    }

    /// Call when the detector returns (successfully or not).
    public mutating func detectorDidFinish() {
        isBusy = false
    }

    /// True while an inference is in flight.
    public private(set) var isBusy: Bool = false
}
