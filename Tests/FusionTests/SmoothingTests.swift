import Foundation
import Testing
@testable import Fusion

// Spec tests for docs/LIVE_FEED.md F8/F9. Tasks T-010 and T-011 enable these.

@Suite("One Euro filter (T-010)")
struct OneEuroFilterTests {
    static let frame = 1.0 / 60.0

    /// Deterministic pseudo-noise in [-1, 1] (no RNG dependency, identical on every platform).
    static func noise(_ i: Int) -> Double {
        let x = sin(Double(i) * 12.9898) * 43_758.5453
        return (x - x.rounded(.down)) * 2 - 1
    }

    @Test
    func firstSamplePassesThrough() {
        var filter = OneEuroFilter()
        #expect(filter.filter(42, at: 0) == 42)
    }

    @Test
    func constantSignalIsUnchanged() {
        var filter = OneEuroFilter()
        for i in 0..<120 {
            #expect(abs(filter.filter(10, at: Double(i) * Self.frame) - 10) < 1e-12)
        }
    }

    @Test
    func stillJitterIsAttenuated() {
        var filter = OneEuroFilter()
        var rawDiffs = 0.0, filteredDiffs = 0.0
        var lastRaw = 100.0, lastFiltered = 100.0
        _ = filter.filter(100, at: 0)
        for i in 1..<600 {
            let raw = 100 + Self.noise(i)                 // ±1 pt of sensor jitter
            let out = filter.filter(raw, at: Double(i) * Self.frame)
            rawDiffs += (raw - lastRaw) * (raw - lastRaw)
            filteredDiffs += (out - lastFiltered) * (out - lastFiltered)
            lastRaw = raw
            lastFiltered = out
        }
        #expect(filteredDiffs.squareRoot() * 5 <= rawDiffs.squareRoot())
    }

    @Test
    func fastPanHasSmallLag() {
        // 600 pt/s pan (a 30°/s pan at ~20 pt per degree). After 0.5 s, lag must be under 10 pt (~0.5°).
        var filter = OneEuroFilter()
        var out = 0.0
        var truth = 0.0
        for i in 0...60 {
            let t = Double(i) * Self.frame
            truth = 600 * t
            out = filter.filter(truth, at: t)
        }
        #expect(truth - out < 10)
        #expect(truth - out >= 0)    // never overshoots on a ramp
    }

    @Test
    func stepDoesNotOvershoot() {
        var filter = OneEuroFilter()
        _ = filter.filter(0, at: 0)
        var out = 0.0
        for i in 1...30 {
            out = filter.filter(100, at: Double(i) * Self.frame)
            #expect(out <= 100 + 1e-9)
        }
        #expect(out > 95)
    }

    @Test
    func nonIncreasingTimesLeaveHistoryUnchanged() {
        var filter = OneEuroFilter()
        _ = filter.filter(0, at: 0)
        let last = filter.filter(10, at: Self.frame)
        var control = filter
        #expect(filter.filter(500, at: Self.frame) == last)
        #expect(filter.filter(-500, at: 0) == last)
        let expected = control.filter(20, at: 2 * Self.frame)
        #expect(filter.filter(20, at: 2 * Self.frame) == expected)
    }

    @Test
    func resetForgetsHistory() {
        var filter = OneEuroFilter()
        _ = filter.filter(0, at: 0)
        _ = filter.filter(1, at: Self.frame)
        filter.reset()
        #expect(filter.filter(500, at: 1) == 500)
    }
}

@Suite("Visibility hysteresis (T-011)")
struct VisibilityHysteresisTests {
    @Test
    func appearsAtEnterThreshold() {
        var h = VisibilityHysteresis(enterThreshold: 0.6, exitThreshold: 0.4, minimumDwell: 0)
        #expect(h.update(score: 0.5, at: 0) == false)
        #expect(h.update(score: 0.6, at: 0.1) == true)
    }

    @Test
    func staysVisibleInBand() {
        var h = VisibilityHysteresis(enterThreshold: 0.6, exitThreshold: 0.4, minimumDwell: 0)
        _ = h.update(score: 0.9, at: 0)
        #expect(h.update(score: 0.45, at: 0.1) == true)
        #expect(h.update(score: 0.39, at: 0.2) == false)
    }

    @Test
    func exitIsStrictAndDwellAppliesInBothDirections() {
        var h = VisibilityHysteresis(enterThreshold: 0.6, exitThreshold: 0.4, minimumDwell: 0.5)
        #expect(h.update(score: 0.3, at: 0) == false)
        #expect(h.update(score: 0.6, at: 0.25) == true)
        #expect(h.update(score: 0.4, at: 0.75) == true)
        #expect(h.update(score: 0.3, at: 1) == false)
        #expect(h.update(score: 0.9, at: 1.25) == false)
        #expect(h.update(score: 0.6, at: 1.5) == true)
    }

    @Test
    func noFlicker() {
        var h = VisibilityHysteresis(enterThreshold: 0.6, exitThreshold: 0.4, minimumDwell: 0.5)
        var toggles: [TimeInterval] = []
        var last = false
        for i in 0..<600 {                       // 10 s at 60 Hz
            let t = Double(i) / 60
            let score = i.isMultiple(of: 2) ? 0.65 : 0.35   // worst case: crosses both thresholds every frame
            let visible = h.update(score: score, at: t)
            if visible != last { toggles.append(t); last = visible }
        }
        for (a, b) in zip(toggles, toggles.dropFirst()) {
            #expect(b - a >= 0.5 - 1e-9)
        }
    }

    @Test
    func dwellDelaysHide() {
        var h = VisibilityHysteresis(enterThreshold: 0.6, exitThreshold: 0.4, minimumDwell: 0.5)
        #expect(h.update(score: 0.9, at: 0) == true)
        #expect(h.update(score: 0.0, at: 0.2) == true)
        #expect(h.update(score: 0.0, at: 0.6) == false)
    }
}
