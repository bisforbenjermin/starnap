import Foundation
import Testing
@testable import Detection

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

    @Test
    func everyNthFrameWhenIdle() {
        #expect(Self.submittedFrames(everyNth: 3, latency: 1, frames: 10) == [0, 3, 6, 9])
        #expect(Self.submittedFrames(everyNth: 1, latency: 1, frames: 4) == [0, 1, 2, 3])
    }

    @Test
    func dropsWhileBusy() {
        // Detector takes 5 frames: submissions at 0, then the first frame after it finishes at 5.
        #expect(Self.submittedFrames(everyNth: 2, latency: 5, frames: 12) == [0, 5, 10])
    }

    @Test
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

    @Test
    func cadenceStartsAtFirstObservedFrame() {
        var scheduler = DetectionScheduler(everyNthFrame: 3)
        let first = scheduler.shouldSubmit(frameIndex: 41)
        #expect(first)
        scheduler.detectorDidFinish()
        let second = scheduler.shouldSubmit(frameIndex: 42)
        #expect(!second)
        #expect(!scheduler.isBusy)
        let third = scheduler.shouldSubmit(frameIndex: 43)
        #expect(!third)
        let fourth = scheduler.shouldSubmit(frameIndex: 44)
        #expect(fourth)
    }

    @Test func boxCenter() {
        let box = DetectedObject.Box(x: 0.25, y: 0.5, width: 0.5, height: 0.25)
        #expect(box.center.x == 0.5)
        #expect(box.center.y == 0.625)
    }
}
