import Foundation
import Testing
@testable import Aircraft

@Suite("ADS-B")
struct AircraftTests {
    @Test(.disabled("P3c: dead reckoning to now within tolerance"))
    func deadReckoningToNowWithinTolerance() {}

    @Test(.disabled("P3c: stale reports are flagged with their data age"))
    func staleReportsAreFlaggedWithTheirDataAge() {}

    private func sample() -> AircraftState {
        AircraftState(
            icao24: "a1b2c3", callsign: "TEST42", latitude: .init(degrees: 45), longitude: .init(degrees: -90),
            geometricAltitudeMeters: 9000, baroAltitudeMeters: 8950, groundSpeedMetersPerSecond: 210,
            trackTrueNorth: .init(degrees: 175), verticalRateMetersPerSecond: -3.5,
            positionTimestamp: Date(timeIntervalSince1970: 1_800_000_000.25), source: "test", license: "test-only"
        )
    }

    @Test func fullAircraftStateRoundTripsThroughJSON() throws {
        let original = sample()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(AircraftState.self, from: data) == original)
    }

    @Test func minimalAircraftStateRoundTripsThroughJSON() throws {
        var original = sample()
        original.callsign = nil
        original.geometricAltitudeMeters = nil
        original.baroAltitudeMeters = nil
        original.groundSpeedMetersPerSecond = nil
        original.trackTrueNorth = nil
        original.verticalRateMetersPerSecond = nil
        original.license = nil
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(AircraftState.self, from: data) == original)
    }
}
