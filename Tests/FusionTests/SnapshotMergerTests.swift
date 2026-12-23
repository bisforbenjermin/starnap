import Foundation
import Testing
import StarnapCore
@testable import Fusion

// Spec tests for T-006 (`SnapshotMerger.merge`). Depends on T-005 (extrapolation).

@Suite("Snapshot merging")
struct SnapshotMergerTests {
    typealias Fixture = FusionFixtures

    @Test
    func dropsStaleSnapshots() {
        let fresh = Fixture.snapshot("stars", epoch: Fixture.t0, validFor: 2,
                               [Fixture.candidate("hip:11767", azimuthDegrees: 0.5, altitudeDegrees: 51)])
        let stale = Fixture.snapshot("satellites", epoch: Fixture.t0.addingTimeInterval(-10), validFor: 5,
                               [Fixture.candidate("norad:25544", azimuthDegrees: 200, altitudeDegrees: 40)])
        let merged = SnapshotMerger.merge([fresh, stale], at: Fixture.t0.addingTimeInterval(1))
        #expect(merged.map(\.id.rawValue) == ["hip:11767"])
    }

    @Test
    func duplicatesKeepNewest() {
        let older = Fixture.snapshot("b-feed", epoch: Fixture.t0, validFor: 10,
                               [Fixture.candidate("icao:a1b2c3", azimuthDegrees: 10, altitudeDegrees: 10, name: "older")])
        let newer = Fixture.snapshot("c-feed", epoch: Fixture.t0.addingTimeInterval(1), validFor: 10,
                               [Fixture.candidate("icao:a1b2c3", azimuthDegrees: 11, altitudeDegrees: 10,
                                            epoch: Fixture.t0.addingTimeInterval(1), name: "newer")])
        let tie = Fixture.snapshot("a-feed", epoch: Fixture.t0.addingTimeInterval(1), validFor: 10,
                             [Fixture.candidate("icao:a1b2c3", azimuthDegrees: 12, altitudeDegrees: 10,
                                          epoch: Fixture.t0.addingTimeInterval(1), name: "tie-first-source")])
        let merged = SnapshotMerger.merge([older, newer, tie], at: Fixture.t0.addingTimeInterval(2))
        #expect(merged.map(\.displayName) == ["tie-first-source"])
    }

    @Test
    func extrapolatesToFrameTime() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let snap = Fixture.snapshot("satellites", epoch: Fixture.t0, validFor: 5,
                              [Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)])
        let merged = SnapshotMerger.merge([snap], at: Fixture.t0.addingTimeInterval(2))
        #expect(merged.count == 1)
        #expect(merged.first?.epoch == Fixture.t0.addingTimeInterval(2))
        #expect(abs((merged.first?.position.altitude.radians ?? 0) - (20 * .pi / 180 + 0.02)) < 1e-12)
    }

    @Test
    func sortedByID() {
        let snap = Fixture.snapshot("mixed", epoch: Fixture.t0, validFor: 5, [
            Fixture.candidate("norad:25544", azimuthDegrees: 1, altitudeDegrees: 1),
            Fixture.candidate("hip:11767", azimuthDegrees: 2, altitudeDegrees: 2),
            Fixture.candidate("body:moon", azimuthDegrees: 3, altitudeDegrees: 3)
        ])
        let merged = SnapshotMerger.merge([snap], at: Fixture.t0)
        #expect(merged.map(\.id.rawValue) == ["body:moon", "hip:11767", "norad:25544"])
    }

    @Test
    func overlappingRangesKeepNewestAtExpiryRegardlessOfInputOrder() {
        let now = Fixture.t0.addingTimeInterval(1)
        let older = Fixture.snapshot("a", epoch: Fixture.t0, validFor: 1, [
            Fixture.candidate("hip:1", azimuthDegrees: 0, altitudeDegrees: 1, name: "first"),
            Fixture.candidate("hip:3", azimuthDegrees: 0, altitudeDegrees: 3, name: "old")
        ])
        let newer = Fixture.snapshot("b", epoch: now, validFor: 1, [
            Fixture.candidate("hip:2", azimuthDegrees: 0, altitudeDegrees: 2, epoch: now, name: "second"),
            Fixture.candidate("hip:3", azimuthDegrees: 0, altitudeDegrees: 3, epoch: now, name: "new")
        ])
        for input in [[older, newer], [newer, older]] {
            let merged = SnapshotMerger.merge(input, at: now)
            #expect(merged.map(\.displayName) == ["first", "second", "new"])
        }
    }

    @Test
    func projectsMixedMotionWithoutChangingProviderData() {
        let fixed = Fixture.candidate("hip:1", azimuthDegrees: 30, altitudeDegrees: 20)
        let velocity = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let moving = Fixture.candidate("norad:2", azimuthDegrees: 30, altitudeDegrees: 20, velocity: velocity)
        let snapshot = Fixture.snapshot("mixed", epoch: Fixture.t0, validFor: 2, [fixed, moving])
        let time = Fixture.t0.addingTimeInterval(1)
        let merged = SnapshotMerger.merge([snapshot], at: time)
        #expect(merged == [fixed.extrapolated(to: time), moving.extrapolated(to: time)])
        #expect(snapshot.candidates == [fixed, moving])
    }

    @Test
    func catalogNumbersFollowLexicalIDOrder() {
        let candidates = ["hip:2", "hip:10", "hip:1"].map {
            Fixture.candidate($0, azimuthDegrees: 10, altitudeDegrees: 20)
        }
        let snapshot = Fixture.snapshot("stars", epoch: Fixture.t0, validFor: 1, candidates)
        let merged = SnapshotMerger.merge([snapshot], at: Fixture.t0)
        #expect(merged.map(\.id) == candidates.map(\.id).sorted())
    }

    @Test
    func mergesThreeThousandWithinFrameBudget() {
        let snapshots = ["norad", "hip", "icao"].map { source in
            let candidates = (100_000..<101_000).map { index in
                Fixture.candidate("\(source):\(index)", azimuthDegrees: Double(index % 360), altitudeDegrees: 30)
            }
            return Fixture.snapshot(source, epoch: Fixture.t0, validFor: 2, candidates)
        }
        let time = Fixture.t0.addingTimeInterval(1)
        let clock = ContinuousClock()
        var samples: [Duration] = []
        for _ in 0..<5 {
            let start = clock.now
            let merged = SnapshotMerger.merge(snapshots, at: time)
            samples.append(start.duration(to: clock.now))
            #expect(merged.count == 3000)
            #expect(merged.first?.id.rawValue == "hip:100000")
            #expect(merged.last?.id.rawValue == "norad:100999")
        }
        let median = samples.sorted()[2]
        print("Snapshot merger median", median)
        #expect(median < .milliseconds(2))
    }
}
