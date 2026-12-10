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

    @Test(.disabled("T-005: no velocity keeps the position and moves the epoch"))
    func noVelocityKeepsPosition() {
        let c = Fixture.candidate("hip:11767", azimuthDegrees: 0.5, altitudeDegrees: 51.2)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(5))
        #expect(moved.position == c.position)
        #expect(moved.epoch == Fixture.t0.addingTimeInterval(5))
    }

    @Test(.disabled("T-005: altitude rate moves along the vertical circle"))
    func altitudeRateMovesAlongVertical() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))
        #expect(abs(moved.position.altitude.radians - (20 * Self.degree + 0.02)) < 1e-12)
        #expect(abs(moved.position.azimuth.radians - 30 * Self.degree) < 1e-12)
    }

    @Test(.disabled("T-005: azimuthal rate on the horizon moves along the horizon"))
    func azimuthalRateOnHorizon() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.01, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 100, altitudeDegrees: 0, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(3))
        #expect(abs(moved.position.azimuth.radians - (100 * Self.degree + 0.03)) < 1e-12)
        #expect(abs(moved.position.altitude.radians) < 1e-12)
    }

    @Test(.disabled("T-005: small step at altitude 60 degrees scales azimuth change by sec(alt)"))
    func smallStepScalesBySecant() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 1e-3, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 200, altitudeDegrees: 60, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(0.1))
        let deltaAz = moved.position.azimuth.radians - 200 * Self.degree
        #expect(abs(deltaAz - 2e-4) < 1e-7)            // 1e-4 rad of arc / cos(60°)
        #expect(abs(moved.position.altitude.radians - 60 * Self.degree) < 1e-7)  // great circle dips ~9e-9 rad
    }

    @Test(.disabled("T-005: motion passes cleanly over the zenith"))
    func passesOverZenith() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: Self.degree)
        let c = Fixture.candidate("icao:a1b2c3", azimuthDegrees: 0, altitudeDegrees: 89, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))   // 2° of arc: 1° up to zenith, 1° down
        #expect(abs(moved.position.altitude.radians - 89 * Self.degree) < 1e-9)
        #expect(abs(moved.position.azimuth.radians - 180 * Self.degree) < 1e-9)
    }

    @Test(.disabled("T-005: negative intervals move backwards"))
    func movesBackwards() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0, altitudeRadiansPerSecond: 0.01)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 30, altitudeDegrees: 20, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(-2))
        #expect(abs(moved.position.altitude.radians - (20 * Self.degree - 0.02)) < 1e-12)
    }

    @Test(.disabled("T-005: azimuth wraps into [0, 2π)"))
    func azimuthWraps() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.1 * Self.degree, altitudeRadiansPerSecond: 0)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 359.9, altitudeDegrees: 0, velocity: v)
        let moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(2))
        #expect(abs(moved.position.azimuth.radians - 0.1 * Self.degree) < 1e-12)
    }

    @Test(.disabled("T-005: every field other than position and epoch is copied unchanged"))
    func otherFieldsCopied() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 0.002, altitudeRadiansPerSecond: 0.003)
        let c = Fixture.candidate("norad:25544", azimuthDegrees: 120, altitudeDegrees: 40, velocity: v)
        var moved = c.extrapolated(to: Fixture.t0.addingTimeInterval(1))
        #expect(moved.position.refracted == c.position.refracted)
        moved.position = c.position
        moved.epoch = c.epoch
        #expect(moved == c)
    }
}
