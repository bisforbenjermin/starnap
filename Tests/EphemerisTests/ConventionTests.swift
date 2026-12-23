import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// One test per sign or convention mistake in docs/COORDINATES.md §12, each built so that the
/// mistake fails it by a wide margin (degrees, not arcseconds).
@Suite("Conventions")
struct ConventionTests {
    static func observer(latitude: Double, longitude: Double, height: Double = 0) -> Observer {
        Observer(latitude: SkyAngle(degrees: latitude), longitude: SkyAngle(degrees: longitude), heightMeters: height,
                 horizontalAccuracyMeters: 0)
    }

    /// 2024-03-20T12:00Z (equinox day): the Sun is near the zenith at 0° E, setting in the west at
    /// 90° E (local 18:00) and rising in the east at 90° W (local 06:00).
    @Test func longitudeIsEastPositive() throws {
        let ephemeris = try EphemerisVectorTests.ephemeris.get()
        let time = try StandardTimeScales().astroTime(for: try #require(ISO8601DateFormatter().date(from: "2024-03-20T12:00:00Z")))
        let noon = try ephemeris.position(of: .sun, for: Self.observer(latitude: 0, longitude: 0), at: time, atmosphere: nil)
        let east = try ephemeris.position(of: .sun, for: Self.observer(latitude: 0, longitude: 90), at: time, atmosphere: nil)
        let west = try ephemeris.position(of: .sun, for: Self.observer(latitude: 0, longitude: -90), at: time, atmosphere: nil)
        #expect(noon.horizontal.altitude.degrees > 85)
        #expect(abs(east.horizontal.azimuth.degrees - 270) < 5 && abs(east.horizontal.altitude.degrees) < 5)
        #expect(abs(west.horizontal.azimuth.degrees - 90) < 5 && abs(west.horizontal.altitude.degrees) < 5)
    }

    /// Points 10 km north, east, south and west of the observer, at its height.
    @Test func azimuthIsFromTrueNorthClockwise() {
        let frame = ObserverFrame(observer: Self.observer(latitude: 45, longitude: 10, height: 0))
        let step = 10_000 / 6_371_000 * 180 / Double.pi
        let targets: [(Double, Double, Double)] = [(45 + step, 10, 0), (45, 10 + step / cos(Double.pi / 4), 90),
                                                   (45 - step, 10, 180), (45, 10 - step / cos(Double.pi / 4), 270)]
        for (lat, lon, azimuth) in targets {
            let h = frame.horizontal(fromGeodeticLatitude: SkyAngle(degrees: lat), longitude: SkyAngle(degrees: lon),
                                     heightMeters: 0, atmosphere: nil).horizontal
            #expect(abs(h.azimuth.degrees - azimuth) < 0.5, "expected azimuth \(azimuth)°, got \(h.azimuth.degrees)°")
            #expect(h.altitude.degrees < 0 && h.altitude.degrees > -0.1, "Earth curvature: just below the horizon")
        }
    }

    /// ENU is right-handed and "up" is the geodetic normal (not the geocentric direction).
    @Test func enuIsRightHandedAndGeodetic() {
        let latitude = 45.0, longitude = 10.0
        let frame = ObserverFrame(observer: Self.observer(latitude: latitude, longitude: longitude))
        let east = frame.itrsToENU.rows[0], north = frame.itrsToENU.rows[1], up = frame.itrsToENU.rows[2]
        let e = Vector3(east), n = Vector3(north), u = Vector3(up)
        #expect((e.cross(n) - u).length < 1e-15)
        let phi = latitude * Double.pi / 180, lambda = longitude * Double.pi / 180
        let normal = Vector3(cos(phi) * cos(lambda), cos(phi) * sin(lambda), sin(phi))
        #expect((u - normal).length < 1e-15)
        let geocentric = frame.positionITRS * (1 / frame.positionITRS.length)
        #expect(SkyAngle(radians: acos(geocentric.dot(u))).degrees > 0.18)  // 0.19° apart at 45°
    }

    /// A TEME point straight above the observer (rotated with the documented ITRS = R3(θ₈₂)·TEME,
    /// θ₈₂ taken from the ERFA/Skyfield fixture) must be at the zenith. A sign error moves it by 2θ.
    @Test func temePointAboveObserverIsAtZenith() throws {
        let orientation = try Fixtures.load("earth_orientation.json",
                                            as: FixtureFile<EphemerisVectorHeader, EarthOrientationCase>.self).cases
        let scales = try Fixtures.load("timescales.json", as: TimeScaleFile.self).cases
        let observer = Self.observer(latitude: -33.8688, longitude: 151.2093, height: 58)
        for c in orientation {
            let time = try #require(scales.first { $0.scales.utc == c.utc }).scales.astroTime
            let above = WGS84.itrs(latitude: observer.latitude, longitude: observer.longitude, heightMeters: 500_000)
            let theta = c.gmst82
            let teme = Vector3(cos(theta) * above.x - sin(theta) * above.y, sin(theta) * above.x + cos(theta) * above.y,
                               above.z)
            let h = TopocentricFrame(observer: observer, time: time).horizontal(fromTEMEPositionMeters: teme, atmosphere: nil)
            #expect(h.horizontal.altitude.degrees > 90 - 1e-6, "\(c.utc): \(h.horizontal.altitude.degrees)°")
            #expect(abs(h.rangeMeters - 499_942) < 100)
        }
    }

    /// Aberration moves a direction toward the observer's velocity (the apex), by v/c radians at 90°.
    @Test func aberrationShiftsTowardApex() {
        let beta = Vector3(0, 1e-4, 0)
        let moved = Motion.aberrate(Vector3(1, 0, 0), beta: beta, inverseGamma: (1 - beta.dot(beta)).squareRoot())
        #expect(moved.y > 0)
        #expect(abs(SkyAngle(radians: asin(moved.y)).arcseconds - 20.626) < 0.01)
        #expect(abs(moved.length - 1) < 1e-15)
    }

    @Test func refractionRaisesObjects() {
        for degrees in [-2.0, -0.5, 0, 10, 45, 89] {
            let h = SkyAngle(degrees: degrees)
            #expect(Refraction.apparentAltitude(fromGeometric: h, atmosphere: .standard).radians > h.radians)
        }
        #expect(abs(Refraction.apparentAltitude(fromGeometric: SkyAngle(degrees: 0), atmosphere: .standard).degrees - 0.48) < 0.1)
    }

    /// Diurnal motion is dh/dt = ω cos φ sin A for every star: stars rise in the east and set in the
    /// west in both hemispheres. A reversed rotation, or west-positive azimuth, flips the sign.
    @Test func starsRiseInTheEast() throws {
        let fixture = try Fixtures.load("stars_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self)
        let stars = Dictionary(uniqueKeysWithValues: (fixture.header.stars ?? []).map { ($0.id, $0.astrometry) })
        var rising = 0, setting = 0
        for c in fixture.cases {
            let frame = try topocentricFrame(site: c.site, utc: c.utc, sites: fixture.header.sites,
                                             timescales: fixture.header.timescales)
            let state = frame.state(of: try #require(stars[c.body]), atmosphere: nil)
            let latitude = frame.observer.latitude.radians, azimuth = state.horizontal.azimuth.radians
            let expected = AstroConstants.earthRotationRate * cos(latitude) * sin(azimuth)
            let rate = state.angularVelocity.altitudeRadiansPerSecond
            #expect(abs(rate - expected) < 1e-6 * AstroConstants.earthRotationRate, "\(c.name) at \(c.site)")
            if sin(azimuth) > 0.05 { rising += rate > 0 ? 1 : 0 }
            if sin(azimuth) < -0.05 { setting += rate < 0 ? 1 : 0 }
        }
        #expect(rising > 500 && setting > 500)
    }
}
