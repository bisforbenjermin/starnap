import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

@Suite("WGS84 geodesy")
struct GeodesyTests {
    @Test func geodesyMatchesERFA() throws {
        let cases = try Fixtures.load("geodesy.json", as: FixtureFile<EphemerisVectorHeader, GeodesyCase>.self).cases
        #expect(cases.count == 350)
        for c in cases {
            let r = WGS84.itrs(latitude: SkyAngle(degrees: c.latDeg), longitude: SkyAngle(degrees: c.lonDeg),
                               heightMeters: c.heightM)
            #expect((r - Vector3(c.itrsM)).length < 1e-4, "\(c.latDeg), \(c.lonDeg), \(c.heightM) m")
        }
    }

    /// geodetic → ITRS → geodetic. Starts from the computed (unrounded) ITRS vector: near the poles the
    /// fixture's 1 µm rounding alone moves the longitude by 1e−9 rad.
    @Test func geodeticRoundTrip() throws {
        let cases = try Fixtures.load("geodesy.json", as: FixtureFile<EphemerisVectorHeader, GeodesyCase>.self).cases
        for c in cases {
            let latitude = SkyAngle(degrees: c.latDeg), longitude = SkyAngle(degrees: c.lonDeg)
            let back = WGS84.geodetic(fromITRS: WGS84.itrs(latitude: latitude, longitude: longitude, heightMeters: c.heightM))
            #expect(abs(back.latitude.radians - latitude.radians) < 1e-13, "\(c.latDeg), \(c.lonDeg), \(c.heightM) m")
            #expect(abs(back.heightMeters - c.heightM) < 1e-6, "\(c.latDeg), \(c.lonDeg), \(c.heightM) m")
            if abs(c.latDeg) < 90 {
                #expect(abs(angleDifference(back.longitude.radians, longitude.radians)) < 1e-13, "\(c.latDeg), \(c.lonDeg)")
            }
        }
    }
}

@Suite("Refraction")
struct RefractionTests {
    func cases() throws -> [RefractionCase] {
        try Fixtures.load("refraction.json", as: FixtureFile<EphemerisVectorHeader, RefractionCase>.self).cases
    }

    /// Every fixture altitude (−1° … 89.5°) under four weather conditions, against Skyfield's iteration.
    @Test func refractionMatchesReference() throws {
        let all = try cases()
        #expect(all.count == 72)
        for c in all {
            let apparent = Refraction.apparentAltitude(fromGeometric: SkyAngle(degrees: c.trueAltDeg), atmosphere: c.atmosphere)
            #expect(abs(apparent.degrees - c.apparentAltDeg) * 3600 < 0.1, "h = \(c.trueAltDeg)°, \(c.atmosphere)")
            let bennett = Refraction.bennett(apparentAltitude: SkyAngle(degrees: c.trueAltDeg), atmosphere: c.atmosphere)
            #expect(abs(bennett.degrees - c.bennettDeg) < 2e-9, "R(\(c.trueAltDeg)°), \(c.atmosphere)")
        }
    }

    /// The taper below −1° keeps h → h_apparent continuous and strictly increasing (no jump when an
    /// object sets), and refraction vanishes at −5°.
    @Test func taperIsContinuousAndMonotonic() {
        for atmosphere in [Atmosphere.standard, Atmosphere(temperatureCelsius: -20, pressureHectopascals: 1030)] {
            var previous = -Double.infinity
            for step in 0...800 {
                let h = -7 + Double(step) * 0.01
                let a = Refraction.apparentAltitude(fromGeometric: SkyAngle(degrees: h), atmosphere: atmosphere).degrees
                #expect(a > previous, "not increasing at \(h)°")
                #expect(a - previous < 0.03 || previous == -.infinity, "jump at \(h)°")
                if h <= -5 { #expect(abs(a - h) < 1e-12) }
                #expect(a >= h - 1e-12)
                previous = a
            }
        }
    }

    @Test func inverseRoundTrip() {
        let conditions = [Atmosphere.standard, Atmosphere(temperatureCelsius: 30, pressureHectopascals: 1000),
                          Atmosphere(temperatureCelsius: -12, pressureHectopascals: 600)]
        for atmosphere in conditions {
            for step in 0...200 {
                let h = -10 + Double(step) * 0.5
                let apparent = Refraction.apparentAltitude(fromGeometric: SkyAngle(degrees: h), atmosphere: atmosphere)
                let back = Refraction.geometricAltitude(fromApparent: apparent, atmosphere: atmosphere)
                #expect(abs(back.degrees - h) < 1e-9, "h = \(h)°")
            }
        }
    }

    @Test func finiteHeightFactor() {
        // Reference values of 1 − (H/Δh)(1 − e^(−Δh/H)), H = 8434 m, evaluated in Python.
        #expect(Refraction.finiteHeightFactor(heightAboveObserverMeters: 0) == 0)
        #expect(Refraction.finiteHeightFactor(heightAboveObserverMeters: -250) == 0)
        #expect(abs(Refraction.finiteHeightFactor(heightAboveObserverMeters: 1_000) - 0.057008638631350306) < 1e-12)
        #expect(abs(Refraction.finiteHeightFactor(heightAboveObserverMeters: 10_000) - 0.4142918058049606) < 1e-12)
        #expect(abs(Refraction.finiteHeightFactor(heightAboveObserverMeters: 400_000) - 0.978915) < 1e-6)
        #expect(Refraction.finiteHeightFactor(heightAboveObserverMeters: 1e-9) >= 0)
    }

    @Test func internationalStandardAtmosphere() {
        let sea = Atmosphere.internationalStandard(heightMeters: 0)
        #expect(sea.temperatureCelsius == 15 && sea.pressureHectopascals == 1013.25)
        let denver = Atmosphere.internationalStandard(heightMeters: 1_609)
        #expect(abs(denver.temperatureCelsius - 4.5415) < 1e-9)
        #expect(abs(denver.pressureHectopascals - 834.3110380927025) < 1e-9)
    }

    @Test func noAtmosphereMeansNoRefraction() {
        let vacuum = Atmosphere(temperatureCelsius: 10, pressureHectopascals: 0)
        let h = SkyAngle(degrees: 0.5)
        #expect(abs(Refraction.apparentAltitude(fromGeometric: h, atmosphere: vacuum).radians - h.radians) < 1e-15)
        #expect(abs(Refraction.geometricAltitude(fromApparent: h, atmosphere: vacuum).radians - h.radians) < 1e-15)
    }
}
