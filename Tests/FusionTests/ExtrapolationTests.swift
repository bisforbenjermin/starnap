import Foundation
import Testing
import StarnapCore
@testable import Fusion

// Spec tests for T-005 (`SkyCandidate.extrapolated(to:)`). Enable each by removing `.disabled(...)`;
// do not change the assertions or tolerances.

@Suite("Candidate extrapolation")
struct ExtrapolationTests {
    typealias Fixture = FusionFixtures
    static let degree = Double.pi / 180

    @Test
    func noVelocityKeepsPosition() {
        let c = Fixture.candidate("hip:11767", azimuthDegrees: 0.5, altitudeDegrees: 51.2)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(5))
        #expect(moved.position == c.position)
        #expect(moved.epoch == Fixture.t0.addingTimeInterval(5))
    }

    @Test
    func altitudeRateMovesAlongVertical() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))
        #expect(abs(moved.position.altitude.radians - (20 * Self.degree + 0.02)) < 1e-12)
        #expect(abs(moved.position.azimuth.radians - 30 * Self.degree) < 1e-12)
    }

    @Test
    func azimuthalRateOnHorizon() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.01, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 100, altitudeDegrees: 0, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(3))
        #expect(abs(moved.position.azimuth.radians - (100 * Self.degree + 0.03)) < 1e-12)
        #expect(abs(moved.position.altitude.radians) < 1e-12)
    }

    @Test
    func smallStepScalesBySecant() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 1e-3, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 200, altitudeDegrees: 60, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(0.1))
        let deltaAz = moved.position.azimuth.radians - 200 * Self.degree
        #expect(abs(deltaAz - 2e-4) < 1e-7)            // 1e-4 rad of arc / cos(60°)
        #expect(abs(moved.position.altitude.radians - 60 * Self.degree) < 1e-7)  // great circle dips ~9e-9 rad
    }

    @Test
    func passesOverZenith() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: Self.degree)
        let c = Fixture.candidate("icao:a1b2c3", azimuthDegrees: 0, altitudeDegrees: 89, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))   // 2° of arc: 1° up to zenith, 1° down
        #expect(abs(moved.position.altitude.radians - 89 * Self.degree) < 1e-9)
        #expect(abs(moved.position.azimuth.radians - 180 * Self.degree) < 1e-9)
    }

    @Test
    func movesBackwards() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(-2))
        #expect(abs(moved.position.altitude.radians - (20 * Self.degree - 0.02)) < 1e-12)
    }

    @Test
    func azimuthWraps() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.1 * Self.degree, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 359.9, altitudeDegrees: 0, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))
        #expect(abs(moved.position.azimuth.radians - 0.1 * Self.degree) < 1e-12)
    }

    @Test
    func otherFieldsCopied() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.002, altitudeRadiansPerSecond: 0.003)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 120, altitudeDegrees: 40, velocity: v)
        var moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(1))
        #expect(moved.position.refracted == c.position.refracted)
        moved.position = c.position
        moved.epoch = c.epoch
        #expect(moved == c)
    }

    @Test
    func zeroVelocityChangesOnlyEpoch() {
        var expected = Fixture.candidate("hip:11767", azimuthDegrees: 12, altitudeDegrees: 53, velocity: .zero)
        let time = Fixture.t0.addingTimeInterval(2)
        let moved = expected.extrapolated(to: time)
        expected.epoch = time
        #expect(moved == expected)
    }

    @Test
    func diagonalQuarterTurnFromNorth() {
        // Equal east and up rates take a north-facing vector to the midpoint between east and zenith.
        let rate = Double.pi / (2 * sqrt(2.0))
        let velocity = AngularVelocity(azimuthalRadiansPerSecond: rate, altitudeRadiansPerSecond: rate)
        let start = Fixture.candidate("norad:25544", azimuthDegrees: 0, altitudeDegrees: 0, velocity: velocity)
        let moved = start.extrapolated(to: Fixture.t0.addingTimeInterval(1))
        #expect(abs(moved.position.azimuth.radians - Double.pi / 2) < 1e-12)
        #expect(abs(moved.position.altitude.radians - Double.pi / 4) < 1e-12)
    }
}
