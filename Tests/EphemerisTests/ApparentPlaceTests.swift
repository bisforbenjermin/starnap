import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// Worst residuals seen by a test, printed at the end so CI logs record the measured numbers.
struct Residuals {
    private(set) var worst: [String: Double] = [:]

    mutating func record(_ key: String, _ value: Double) { worst[key] = max(worst[key] ?? 0, value) }

    func report(_ title: String) {
        print("\(title): " + worst.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
    }
}

func topocentricFrame(site: String, utc: String, sites: [String: FixtureSite],
                      timescales: [String: FixtureScales]) throws -> TopocentricFrame {
    let observer = try #require(sites[site]).observer
    return TopocentricFrame(observer: observer, time: try #require(timescales[utc]).astroTime)
}

/// Above this geometric altitude the reference's refracted samples (±0.05 s) all lie above −1°,
/// where Skyfield refracts, so its finite-difference rates are meaningful.
let refractedRateFloorDegrees = -0.8

@Suite("Apparent places: Sun, Moon and planets")
struct BodyTests {
    @Test func bodiesMatchReference() throws {
        let fixture = try Fixtures.load("solar_system_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self)
        let ephemeris = try EphemerisVectorTests.ephemeris.get()
        let fit = ephemeris.header.maxFitErrorKm
        #expect(fixture.cases.count == 432)
        var residuals = Residuals()
        for c in fixture.cases {
            let frame = try topocentricFrame(site: c.site, utc: c.utc, sites: fixture.header.sites,
                                             timescales: fixture.header.timescales)
            let body = try #require(SolarSystemBody(rawValue: String(c.body.dropFirst("body:".count))))
            let label = "\(c.name) at \(c.site) \(c.utc)"
            let geometric = try ephemeris.state(of: body, frame: frame, atmosphere: nil)
            residuals.record(c.name, arcseconds(geometric.horizontal, c.geometric))
            // Skyfield deflects light by the Sun (≤ 0.44″ at 1° from it in these cases); Starnap does not (§6).
            #expect(arcseconds(geometric.horizontal, c.geometric) < 2, "\(label)")
            let distanceError = abs((geometric.rangeMeters ?? 0) / 1000 - (c.distanceKm ?? 0))
            let distanceTolerance = 1.5 * ((fit[body.rawValue] ?? 0) + (body == .moon ? 0 : fit["emb"] ?? 0)) + 0.01
            #expect(distanceError < distanceTolerance, "\(label) distance \(distanceError) km")
            let rate = rateError(geometric.angularVelocity, azimuthalDeg: c.rateAzimuthal, altitudeDeg: c.rateAltitude)
            residuals.record("rate", rate)
            residuals.record("distance km " + c.name, distanceError)
            #expect(rate < 0.02, "\(label) rate \(rate)″/s")
            guard c.altGeometricDeg >= -1 else { continue }
            let refracted = try ephemeris.state(of: body, frame: frame, atmosphere: fixtureAtmosphere)
            residuals.record("refracted " + c.name, arcseconds(refracted.horizontal, c.refracted))
            #expect(arcseconds(refracted.horizontal, c.refracted) < 2, "\(label) refracted")
            guard c.altGeometricDeg > refractedRateFloorDegrees else { continue }
            let refractedRate = rateError(refracted.angularVelocity, azimuthalDeg: c.rateAzimuthalRefracted,
                                          altitudeDeg: c.rateAltitudeRefracted)
            residuals.record("refracted rate", refractedRate)
            #expect(refractedRate < 0.02, "\(label) refracted rate \(refractedRate)″/s")
        }
        residuals.report("bodies vs Skyfield (arcsec, arcsec/s)")
    }

    @Test func positionAgreesWithState() throws {
        let ephemeris = try EphemerisVectorTests.ephemeris.get()
        let observer = Observer(latitude: SkyAngle(degrees: 39.7392), longitude: SkyAngle(degrees: -104.9903),
                                heightMeters: 1_609, horizontalAccuracyMeters: 5)
        let time = AstroTime(jdUTC: 2_461_384.75, ttMinusUTC: 69.184, ut1MinusUTC: -0.1)
        for body in SolarSystemBody.allCases {
            let position = try ephemeris.position(of: body, for: observer, at: time, atmosphere: .standard)
            let state = try ephemeris.state(of: body, frame: TopocentricFrame(observer: observer, time: time),
                                            atmosphere: .standard)
            #expect(position.horizontal == state.horizontal)
            #expect(position.distanceMeters == state.rangeMeters)
            #expect(position.horizontal.refracted)
        }
    }
}

@Suite("Apparent places: stars")
struct StarRateTests {
    /// Diurnal motion from `state(of:)` against finite differences of the reference directions.
    @Test func starRatesMatchReference() throws {
        let fixture = try Fixtures.load("stars_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self)
        let stars = Dictionary(uniqueKeysWithValues: (fixture.header.stars ?? []).map { ($0.id, $0.astrometry) })
        var residuals = Residuals()
        for c in fixture.cases {
            let frame = try topocentricFrame(site: c.site, utc: c.utc, sites: fixture.header.sites,
                                             timescales: fixture.header.timescales)
            let star = try #require(stars[c.body])
            let geometric = frame.state(of: star, atmosphere: nil)
            #expect(geometric.rangeMeters == nil && geometric.rangeRateMetersPerSecond == nil)
            let rate = rateError(geometric.angularVelocity, azimuthalDeg: c.rateAzimuthal, altitudeDeg: c.rateAltitude)
            residuals.record("rate", rate)
            #expect(rate < 0.02, "\(c.name) at \(c.site) \(c.utc): \(rate)″/s")
            guard c.altGeometricDeg > refractedRateFloorDegrees else { continue }
            let refracted = frame.state(of: star, atmosphere: fixtureAtmosphere)
            let refractedRate = rateError(refracted.angularVelocity, azimuthalDeg: c.rateAzimuthalRefracted,
                                          altitudeDeg: c.rateAltitudeRefracted)
            residuals.record("refracted rate", refractedRate)
            #expect(refractedRate < 0.02, "\(c.name) refracted at \(c.site) \(c.utc): \(refractedRate)″/s")
        }
        residuals.report("star rates vs Skyfield (arcsec/s)")
    }

    @Test func batchEqualsSingle() throws {
        let fixture = try Fixtures.load("stars_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self)
        let stars = (fixture.header.stars ?? []).map(\.astrometry)
        let frame = try topocentricFrame(site: "tromso", utc: "2026-12-10T06:00:00Z", sites: fixture.header.sites,
                                         timescales: fixture.header.timescales)
        for atmosphere in [nil, Atmosphere.standard] {
            let batch = frame.horizontal(of: stars, atmosphere: atmosphere)
            #expect(batch.count == stars.count)
            for (star, fromBatch) in zip(stars, batch) {
                let single = frame.horizontal(of: star, atmosphere: atmosphere)
                #expect(arcseconds(single, fromBatch) < 1e-6)
                #expect(single.refracted == fromBatch.refracted)
            }
        }
    }
}

@Suite("Apparent places: satellites and aircraft")
struct NearEarthTests {
    @Test func satellitesMatchReference() throws {
        let fixture = try Fixtures.load("satellites_altaz.json", as: SatelliteFile.self)
        #expect(fixture.cases.count == 144)
        var residuals = Residuals()
        for c in fixture.cases {
            let frame = try topocentricFrame(site: c.site, utc: c.utc, sites: fixture.header.sites,
                                             timescales: fixture.header.timescales)
            let set = try #require(fixture.elementSets.first { $0.utc == c.utc && $0.omm.noradID == c.norad })
            let position = Vector3(set.temePositionKm) * 1000, velocity = Vector3(set.temeVelocityCentralKmS) * 1000
            let label = "\(c.norad) at \(c.site) \(c.utc)"
            // SGP4's velocity output differs from the derivative of its position by up to ~1.3 m/s here.
            #expect((Vector3(set.temeVelocityKmS) * 1000 - velocity).length < 2, "\(label) SGP4 velocity")
            let s = frame.state(fromTEMEPositionMeters: position, velocityMetersPerSecond: velocity, atmosphere: nil)
            let geometric = Horizontal(azimuth: SkyAngle(degrees: c.azDeg), altitude: SkyAngle(degrees: c.altGeometricDeg),
                                       refracted: false)
            residuals.record("direction", arcseconds(s.horizontal, geometric))
            // Identical TEME vectors: what is left is the 1 mm rounding of the fixture (0.0005″ at 400 km).
            #expect(arcseconds(s.horizontal, geometric) < 0.005, "\(label)")
            let rangeError = abs((s.rangeMeters ?? 0) - c.rangeKm * 1000)
            let rangeRateError = abs((s.rangeRateMetersPerSecond ?? 0) - c.rangeRateKmS * 1000)
            residuals.record("range m", rangeError)
            residuals.record("range rate m/s", rangeRateError)
            #expect(rangeError < 0.05, "\(label) range")
            #expect(rangeRateError < 0.001, "\(label) range rate")
            let rate = rateError(s.angularVelocity, azimuthalDeg: c.rateAzimuthal, altitudeDeg: c.rateAltitude)
            residuals.record("rate", rate)
            #expect(rate < 0.02, "\(label) rate \(rate)″/s")
            let direct = frame.horizontal(fromTEMEPositionMeters: position, atmosphere: nil)
            #expect(direct.horizontal == s.horizontal && direct.rangeMeters == s.rangeMeters)
            guard c.altGeometricDeg >= -1 else { continue }
            let refracted = frame.state(fromTEMEPositionMeters: position, velocityMetersPerSecond: velocity,
                                        atmosphere: fixtureAtmosphere)
            let reference = Horizontal(azimuth: SkyAngle(degrees: c.azDeg), altitude: SkyAngle(degrees: c.altRefractedDeg),
                                       refracted: true)
            residuals.record("refracted", arcseconds(refracted.horizontal, reference))
            // Skyfield stops iterating refraction at 3e−5°; Starnap solves to 1e−12°.
            #expect(arcseconds(refracted.horizontal, reference) < 0.02, "\(label) refracted")
        }
        residuals.report("satellites vs Skyfield (arcsec, arcsec/s)")
    }

    @Test func aircraftMatchReference() throws {
        let fixture = try Fixtures.load("aircraft_altaz.json", as: FixtureFile<AircraftHeader, AircraftCase>.self)
        #expect(fixture.cases.count == 18)
        var residuals = Residuals()
        for c in fixture.cases {
            let frame = ObserverFrame(observer: try #require(fixture.header.sites[c.site]).observer)
            let s = frame.state(fromGeodeticLatitude: SkyAngle(degrees: c.latDeg), longitude: SkyAngle(degrees: c.lonDeg),
                                heightMeters: c.heightM, velocityENUMetersPerSecond: Vector3(c.velocityENU),
                                atmosphere: nil)
            let reference = Horizontal(azimuth: SkyAngle(degrees: c.azDeg), altitude: SkyAngle(degrees: c.altGeometricDeg),
                                       refracted: false)
            let label = "aircraft \(c.aircraft) at \(c.site)"
            residuals.record("direction", arcseconds(s.horizontal, reference))
            #expect(arcseconds(s.horizontal, reference) < 0.01, "\(label)")
            let rangeError = abs((s.rangeMeters ?? 0) - c.rangeKm * 1000)
            let rangeRateError = abs((s.rangeRateMetersPerSecond ?? 0) - c.rangeRateKmS * 1000)
            residuals.record("range m", rangeError)
            residuals.record("range rate m/s", rangeRateError)
            #expect(rangeError < 0.001, "\(label) range")
            #expect(rangeRateError < 0.001, "\(label) range rate")
            let rate = rateError(s.angularVelocity, azimuthalDeg: c.rateAzimuthal, altitudeDeg: c.rateAltitude)
            residuals.record("rate", rate)
            #expect(rate < 0.02, "\(label) rate \(rate)″/s")
        }
        residuals.report("aircraft vs Skyfield (arcsec, arcsec/s)")
    }

    /// An aircraft is refracted by the part of the atmosphere below it only (§9): less than a star
    /// at the same altitude, and not at all at the observer's height.
    @Test func aircraftRefractionIsPartial() {
        let observer = Observer(latitude: SkyAngle(degrees: 51.4769), longitude: SkyAngle(degrees: -0.0005),
                                heightMeters: 46, horizontalAccuracyMeters: 5)
        let frame = ObserverFrame(observer: observer)
        let latitude = SkyAngle(degrees: 51.4769 + 0.5), longitude = SkyAngle(degrees: -0.0005)
        let plain = frame.horizontal(fromGeodeticLatitude: latitude, longitude: longitude, heightMeters: 10_046,
                                     atmosphere: nil).horizontal
        let refracted = frame.horizontal(fromGeodeticLatitude: latitude, longitude: longitude, heightMeters: 10_046,
                                         atmosphere: .standard).horizontal
        let full = Refraction.apparentAltitude(fromGeometric: plain.altitude, atmosphere: .standard)
        let lift = refracted.altitude.radians - plain.altitude.radians
        #expect(lift > 0)
        #expect(lift < 0.6 * (full.radians - plain.altitude.radians))
        #expect(refracted.refracted)
    }
}
