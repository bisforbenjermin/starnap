import Foundation
import Testing
import Satellites

@Suite("Satellites JSON")
struct SatellitesCodableTests {
    private func sample() -> ElementSet {
        ElementSet(
            noradID: 123456, objectName: "TEST", objectID: "2026-001A",
            epoch: Date(timeIntervalSince1970: 1_800_000_000), meanMotionRevPerDay: 15.5,
            eccentricity: 0.001, inclinationDeg: 51.6, raanDeg: 33, argOfPericenterDeg: 72,
            meanAnomalyDeg: 128, bstar: 0.00012, meanMotionDot: 0.00004, meanMotionDDot: -1e-9,
            source: "test", fetchedAt: Date(timeIntervalSince1970: 1_800_000_123)
        )
    }

    @Test func fullElementSetRoundTripsThroughJSON() throws {
        let original = sample()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(ElementSet.self, from: data) == original)
    }

    @Test func minimalElementSetRoundTripsThroughJSON() throws {
        var original = sample()
        original.objectID = nil
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(ElementSet.self, from: data) == original)
    }

    @Test func temeStateRoundTripsThroughJSON() throws {
        let original = TEMEState(
            positionMeters: .init(6_900_000, -200_000, 400_000),
            velocityMetersPerSecond: .init(-100, 7500, 25.5)
        )
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(TEMEState.self, from: data) == original)
    }
}
