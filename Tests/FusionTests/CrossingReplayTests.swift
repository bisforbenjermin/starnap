import Foundation
import Testing
import StarnapCore
@testable import Fusion

/// Synthetic inputs for the future camera association replay. Horizontal motion at
/// altitude zero follows the equator of the horizontal sphere, exactly 2 degrees/s.
/// Neither aircraft's identity can be inferred from the crossing direction alone.
@Suite("Crossing aircraft replay")
struct CrossingReplayTests {
    private let start = FusionFixtures.t0

    private func report(_ rawID: String, bearing: Double, rate: Double, lifetime: Double) throws -> CandidateSnapshot {
        let id = try #require(SkyObjectID(rawValue: rawID))
        let position = Horizontal(azimuth: SkyAngle(degrees: bearing), altitude: .zero, refracted: false)
        let velocity = AngularVelocity(azimuthalRadiansPerSecond: rate * .pi / 180, altitudeRadiansPerSecond: 0)
        let evidence = Provenance(subject: id, method: .transponder, source: rawID, dataTimestamp: start,
                                  confidence: 0.9, rationale: "Synthetic crossing")
        let flight = SkyCandidate(id: id, kind: .aircraft, displayName: rawID, position: position, epoch: start,
                                  angularVelocity: velocity, positionalUncertainty: SkyAngle(degrees: 0.1),
                                  provenance: evidence)
        return FusionFixtures.snapshot(rawID, epoch: start, validFor: lifetime, [flight])
    }

    @Test
    func crossingRetainsBothCandidatesUntilExpiry() throws {
        let east = try report("icao:aaaaaa", bearing: 359, rate: 2, lifetime: 0.5)
        let west = try report("icao:bbbbbb", bearing: 1, rate: -2, lifetime: 1)
        // Independent bearings before and at the north crossing.
        for (elapsed, expected) in [(0.25, [359.5, 0.5]), (0.5, [0.0, 0.0])] {
            let time = start.addingTimeInterval(elapsed)
            let candidates = SnapshotMerger.merge([east, west], at: time)
            #expect(candidates == SnapshotMerger.merge([west, east], at: time))
            #expect(candidates.map(\.id.rawValue) == ["icao:aaaaaa", "icao:bbbbbb"])
            for (candidate, bearing) in zip(candidates, expected) {
                let delta = candidate.position.azimuth.degrees - bearing
                #expect(abs(delta.remainder(dividingBy: 360)) < 1e-9)
                #expect(candidate.provenance.subject == candidate.id)
                #expect(candidate.provenance.dataTimestamp == start)
            }
        }
    }

    @Test
    func lateCrossingSampleDoesNotRestoreAnExpiredReport() throws {
        let east = try report("icao:aaaaaa", bearing: 359, rate: 2, lifetime: 0.5)
        let west = try report("icao:bbbbbb", bearing: 1, rate: -2, lifetime: 1)
        let capture = start.addingTimeInterval(0.5)
        // A three-frame delay at 60/120 Hz during a 30 degree/s pan.
        for (hz, panDegrees, westDegrees) in [(60.0, 1.5, 359.9), (120.0, 0.75, 359.95)] {
            let display = capture.addingTimeInterval(3 / hz)
            let current = SnapshotMerger.merge([east, west], at: display)
            #expect(current.map(\.id.rawValue) == ["icao:bbbbbb"])
            let remaining = try #require(current.first)
            #expect(remaining.epoch == display)
            #expect(remaining.provenance.dataTimestamp == start)
            // Date has finite precision at this epoch.
            #expect(abs(remaining.position.azimuth.degrees - westDegrees) < 1e-6)
            #expect(abs(display.timeIntervalSince(capture) * 30 - panDegrees) < 1e-5)

            // Re-read old snapshots for the delayed sample, then request the live frame again.
            let history = SnapshotMerger.merge([west, east], at: capture)
            #expect(history.count == 2)
            #expect(SnapshotMerger.merge([west, east], at: display) == current)
        }
    }

    @Test
    func recoveryUsesNewEvidenceAndIgnoresRepeatedExpiredReports() throws {
        let old = try report("icao:aaaaaa", bearing: 359, rate: 2, lifetime: 0.5)
        let west = try report("icao:bbbbbb", bearing: 1, rate: -2, lifetime: 1)
        let received = start.addingTimeInterval(0.75)
        let display = start.addingTimeInterval(0.875)
        let gap = SnapshotMerger.merge([old, west, old], at: display)
        #expect(gap.map(\.id.rawValue) == ["icao:bbbbbb"])

        var update = try #require(old.candidates.first)
        update.epoch = received
        update.provenance.dataTimestamp = received
        update.position.azimuth = SkyAngle(degrees: 0.5)
        let fresh = FusionFixtures.snapshot(old.source, epoch: received, validFor: 1, [update])
        let recovered = SnapshotMerger.merge([old, fresh, west, old], at: display)
        #expect(recovered.map(\.id.rawValue) == ["icao:aaaaaa", "icao:bbbbbb"])
        let east = try #require(recovered.first)
        #expect(east.provenance.dataTimestamp == received)
        #expect(abs(east.position.azimuth.degrees - 0.75) < 1e-9)
        #expect(recovered.last == gap.first)
    }

    @Test
    func sharedDisplayTimesAgreeAcrossCadencesAndDroppedFrames() throws {
        let east = try report("icao:aaaaaa", bearing: 359, rate: 2, lifetime: 0.5)
        let west = try report("icao:bbbbbb", bearing: 1, rate: -2, lifetime: 1)
        // Integer ticks keep corresponding display times identical across schedules.
        func replay(_ ticks: [Int]) -> [Int: [SkyCandidate]] {
            var frames: [Int: [SkyCandidate]] = [:]
            for tick in ticks {
                let time = start.addingTimeInterval(Double(tick) / 120)
                let reports = tick.isMultiple(of: 2) ? [east, west] : [west, east]
                frames[tick] = SnapshotMerger.merge(reports, at: time)
            }
            return frames
        }

        let fast = replay(Array(0...122))
        let standard = replay(Array(stride(from: 0, through: 122, by: 2)))
        let interrupted = replay([0, 1, 22, 59, 60, 65, 70, 119, 120, 122])
        for schedule in [standard, interrupted] {
            for tick in schedule.keys.sorted() {
                #expect(schedule[tick] == fast[tick], "Candidate mismatch at tick \(tick)")
            }
        }
        #expect(fast[60]?.count == 2)
        #expect(fast[61]?.map(\.id.rawValue) == ["icao:bbbbbb"])
        #expect(fast[120]?.count == 1)
        #expect(fast[121]?.isEmpty == true)
        #expect(interrupted[122]?.isEmpty == true)
    }
}
