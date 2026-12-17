import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// The bundled Chebyshev file against barycentric vectors read straight from DE421 with jplephem,
/// at 40 random dates in 1900–2050 plus the alt/az fixture dates.
@Suite("Bundled ephemeris vs DE421")
struct EphemerisVectorTests {
    static let ephemeris = Result(catching: { try ChebyshevEphemeris.bundled() })

    func load() throws -> (ChebyshevEphemeris, FixtureFile<EphemerisVectorHeader, EphemerisVectorCase>) {
        (try Self.ephemeris.get(), try Fixtures.load("ephemeris_vectors.json"))
    }

    @Test func fileIdentifiesItsSource() throws {
        let (ephemeris, fixture) = try load()
        #expect(ephemeris.header.source == fixture.header.ephemeris)
        #expect(ephemeris.header.sourceSHA256 == fixture.header.ephemerisSHA256)
        #expect(ephemeris.coverage == 2_415_020.5...2_469_807.5)
        #expect(ephemeris.header.frame == "ICRF")
    }

    @Test func barycentricPositionsMatchDE421() throws {
        let (ephemeris, fixture) = try load()
        #expect(fixture.cases.count == 48)
        let fit = ephemeris.header.maxFitErrorKm
        var worst: [String: Double] = [:]
        for c in fixture.cases {
            let pairs: [(SolarSystemBody, [Double])] = [
                (.sun, c.sunKm), (.moon, c.moonKm), (.mercury, c.mercuryKm), (.venus, c.venusKm), (.mars, c.marsKm),
                (.jupiter, c.jupiterKm), (.saturn, c.saturnKm), (.uranus, c.uranusKm), (.neptune, c.neptuneKm)
            ]
            for (body, reference) in pairs {
                let error = (try ephemeris.barycentricState(of: body, julianDateTDB: c.jdTDB).positionKm
                    - Vector3(reference)).length
                worst[body.rawValue] = max(worst[body.rawValue] ?? 0, error)
                // The fit error measured by the builder bounds the error; the Moon also carries the EMB's.
                let own = fit[body.rawValue] ?? 0, emb = body == .moon ? fit["emb"] ?? 0 : 0
                #expect(error < 1.5 * (own + emb) + 0.001, "\(body) at JD \(c.jdTDB): \(error) km")
            }
        }
        print("ephemeris vs DE421, worst km: \(worst.sorted { $0.key < $1.key })")
    }

    @Test func earthAndMoonMatchDE421() throws {
        let (ephemeris, fixture) = try load()
        let fit = ephemeris.header.maxFitErrorKm
        var worstVelocity = 0.0
        for c in fixture.cases {
            let earth = try ephemeris.earthBarycentricState(julianDateTDB: c.jdTDB)
            let moon = try ephemeris.geocentricMoon(julianDateTDB: c.jdTDB)
            #expect((earth.positionKm - Vector3(c.earthKm)).length < 1.5 * (fit["emb"] ?? 0) + 0.001)
            #expect((moon.positionKm - Vector3(c.moonGeocentricKm)).length < 1.5 * (fit["moon"] ?? 0) + 0.001)
            worstVelocity = max(worstVelocity, (earth.velocityKmPerSecond - Vector3(c.earthVelocityKmS)).length)
        }
        // 1e−5 km/s of observer velocity is 7 µas of aberration.
        #expect(worstVelocity < 1e-5, "Earth velocity error \(worstVelocity) km/s")
    }

    @Test func datesOutsideTheFileThrow() throws {
        let (ephemeris, _) = try load()
        #expect(throws: EphemerisError.self) { try ephemeris.barycentricState(of: .sun, julianDateTDB: 2_415_020.0) }
        #expect(throws: EphemerisError.self) { try ephemeris.earthBarycentricState(julianDateTDB: 2_469_808.0) }
        let observer = Observer(latitude: SkyAngle(degrees: 0), longitude: SkyAngle(degrees: 0), heightMeters: 0,
                                horizontalAccuracyMeters: 0)
        let early = AstroTime(jdUTC: 2_400_000.5, ttMinusUTC: 0, ut1MinusUTC: 0)
        #expect(throws: EphemerisError.self) { try ephemeris.position(of: .mars, for: observer, at: early, atmosphere: nil) }
    }

    /// Spec for T-013: rebuild `ephemeris.bin` and every fixture from DE440s once a machine can reach JPL.
    @Test(.disabled("T-013: the bundled ephemeris is a DE440s re-fit covering 1900-2050"))
    func ephemerisIsBuiltFromDE440s() throws {
        let (ephemeris, fixture) = try load()
        #expect(ephemeris.header.source == "de440s.bsp" && fixture.header.ephemeris == "de440s.bsp")
        #expect(ephemeris.coverage == 2_415_020.5...2_469_807.5)
    }

    @Test func malformedFilesAreRejected() throws {
        #expect(throws: EphemerisError.self) { try ChebyshevEphemeris(data: Data("not an ephemeris".utf8)) }
        let url = try #require(ChebyshevEphemeris.bundledURL)
        let bytes = try Data(contentsOf: url)
        #expect(throws: EphemerisError.self) { try ChebyshevEphemeris(data: bytes.dropLast(8)) }
        var corrupted = bytes
        corrupted[0] = UInt8(ascii: "X")
        #expect(throws: EphemerisError.self) { try ChebyshevEphemeris(data: corrupted) }
    }
}
