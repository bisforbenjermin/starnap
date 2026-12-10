import Foundation
import Testing
import StarnapCore
@testable import Fusion

// Spec tests for T-006 (`SnapshotMerger.merge`). Depends on T-005 (extrapolation).

@Suite("Snapshot merging")
struct SnapshotMergerTests {
    typealias Fixture = FusionFixtures

    @Test(.disabled("T-006: snapshots past validUntil are dropped"))
    func dropsStaleSnapshots() {
        let fresh = Fixture.snapshot("stars", epoch: Fixture.t0, validFor: 2,
                               [Fixture.candidate("hip:11767", azimuthDegrees: 0.5, altitudeDegrees: 51)])
        let stale = Fixture.snapshot("satellites", epoch: Fixture.t0.addingTimeInterval(-10), validFor: 5,
                               [Fixture.candidate("norad:25544", azimuthDegrees: 200, altitudeDegrees: 40)])
        let merged = SnapshotMerger.merge([fresh, stale], at: Fixture.t0.addingTimeInterval(1))
        #expect(merged.map(\.id.rawValue) == ["hip:11767"])
    }

    @Test(.disabled("T-006: duplicate ids keep the newest epoch, then the first source"))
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

    @Test(.disabled("T-006: candidates are extrapolated to the frame time"))
    func extrapolatesToFrameTime() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let snap = Fixture.snapshot("satellites", epoch: Fixture.t0, validFor: 5,
                              [Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)])
        let merged = SnapshotMerger.merge([snap], at: Fixture.t0.addingTimeInterval(2))
        #expect(merged.count == 1)
        #expect(merged.first?.epoch == Fixture.t0.addingTimeInterval(2))
        #expect(abs((merged.first?.position.altitude.radians ?? 0) - (20 * .pi / 180 + 0.02)) < 1e-12)
    }

    @Test(.disabled("T-006: output is sorted by id"))
    func sortedByID() {
        let snap = Fixture.snapshot("mixed", epoch: Fixture.t0, validFor: 5, [
            Fixture.candidate("norad:25544", azimuthDegrees: 1, altitudeDegrees: 1),
            Fixture.candidate("hip:11767", azimuthDegrees: 2, altitudeDegrees: 2),
            Fixture.candidate("body:moon", azimuthDegrees: 3, altitudeDegrees: 3)
        ])
        let merged = SnapshotMerger.merge([snap], at: Fixture.t0)
        #expect(merged.map(\.id.rawValue) == ["body:moon", "hip:11767", "norad:25544"])
    }
}
