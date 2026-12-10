import Foundation
import Testing
@testable import Detection

// Spec tests for T-009 (`DetectionScheduler`). Enable each by removing `.disabled(...)`.

@Suite("Detection scheduling")
struct DetectionSchedulerTests {
    /// Runs `frames` frames; the detector finishes `latency` frames after each submission.
    static func submittedFrames(everyNth: Int, latency: Int, frames: Int) -> [Int] {
        var scheduler = DetectionScheduler(everyNthFrame: everyNth)
        var submitted: [Int] = []
        var finishesAt: Int?
        for frame in 0..<frames {
            if let due = finishesAt, frame >= due {
                scheduler.detectorDidFinish()
                finishesAt = nil
            }
            if scheduler.shouldSubmit(frameIndex: frame) {
                submitted.append(frame)
                finishesAt = frame + latency
            }
        }
        return submitted
    }

    @Test(.disabled("T-009: fast detector runs exactly every Nth frame"))
    func everyNthFrameWhenIdle() {
        #expect(Self.submittedFrames(everyNth: 3, latency: 1, frames: 10) == [0, 3, 6, 9])
        #expect(Self.submittedFrames(everyNth: 1, latency: 1, frames: 4) == [0, 1, 2, 3])
    }

    @Test(.disabled("T-009: frames are dropped while busy, never queued"))
    func dropsWhileBusy() {
        // Detector takes 5 frames: submissions at 0, then the first frame after it finishes at 5.
        #expect(Self.submittedFrames(everyNth: 2, latency: 5, frames: 12) == [0, 5, 10])
    }

    @Test(.disabled("T-009: busy flag follows submit and finish"))
    func busyFlag() {
        var scheduler = DetectionScheduler(everyNthFrame: 2)
        #expect(!scheduler.isBusy)
        let first = scheduler.shouldSubmit(frameIndex: 0)
        #expect(first)
        #expect(scheduler.isBusy)
        let whileBusy = scheduler.shouldSubmit(frameIndex: 2)
        #expect(!whileBusy)                               // busy: dropped
        scheduler.detectorDidFinish()
        #expect(!scheduler.isBusy)
        let afterFinish = scheduler.shouldSubmit(frameIndex: 3)
        #expect(afterFinish)                              // ≥ 2 frames since frame 0, idle
    }

    @Test func boxCenter() {
        let box = DetectedObject.Box(x: 0.25, y: 0.5, width: 0.5, height: 0.25)
        #expect(box.center.x == 0.5)
        #expect(box.center.y == 0.625)
    }
}
