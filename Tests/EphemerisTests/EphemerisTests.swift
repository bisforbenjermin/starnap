import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

@Suite("Time scales")
struct EphemerisTests {
    @Test func j2000JulianDate() {
        // 2000-01-01T12:00:00Z is JD 2451545.0 (UTC; J2000.0 itself is defined in TT).
        let date = ISO8601DateFormatter().date(from: "2000-01-01T12:00:00Z")!
        #expect(abs(AstroTime.julianDate(date) - 2_451_545.0) < 1e-9)
    }

    /// P1a spec: 33 stars + 2 synthetic at 6 sites × 8 times against Skyfield (DE421, IAU 2006/2000A).
    /// Acceptance is 1′; the test holds the measured residuals (≤ 0.06″) to 0.5″ geometric and 1″ refracted.
    @Test func starAltAzMatchesReference() throws {
        let fixture = try Fixtures.load("stars_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self)
        let stars = Dictionary(uniqueKeysWithValues: (fixture.header.stars ?? []).map { ($0.id, $0.astrometry) })
        let transformer = StandardFrameTransformer()
        #expect(fixture.cases.count == 1_680)
        var worstGeometric = 0.0, worstRefracted = 0.0
        for c in fixture.cases {
            let site = try #require(fixture.header.sites[c.site])
            let time = try #require(fixture.header.timescales[c.utc]).astroTime
            let star = try #require(stars[c.body])
            let geometric = transformer.horizontal(of: star, observer: site.observer, time: time, atmosphere: nil)
            worstGeometric = max(worstGeometric, arcseconds(geometric, c.geometric))
            #expect(arcseconds(geometric, c.geometric) < 0.5, "\(c.name) at \(c.site) \(c.utc)")
            // Skyfield applies no refraction below −1° true altitude; Starnap tapers there (§9).
            guard c.altGeometricDeg >= -1 else { continue }
            let refracted = transformer.horizontal(of: star, observer: site.observer, time: time, atmosphere: fixtureAtmosphere)
            worstRefracted = max(worstRefracted, arcseconds(refracted, c.refracted))
            #expect(refracted.refracted)
            #expect(arcseconds(refracted, c.refracted) < 1.0, "\(c.name) refracted at \(c.site) \(c.utc)")
        }
        print("stars vs Skyfield: worst geometric \(worstGeometric)″, refracted \(worstRefracted)″")
    }

    /// P1a spec: refraction at 0°, 5°, 15° and 45° under four weather conditions vs Skyfield's Bennett.
    @Test func refraction() throws {
        let cases = try Fixtures.load("refraction.json", as: FixtureFile<EphemerisVectorHeader, RefractionCase>.self).cases
        let checked = cases.filter { [0.0, 5.0, 15.0, 45.0].contains($0.trueAltDeg) }
        #expect(checked.count == 16)
        for c in checked {
            let apparent = Refraction.apparentAltitude(fromGeometric: SkyAngle(degrees: c.trueAltDeg), atmosphere: c.atmosphere)
            #expect(abs(apparent.degrees - c.apparentAltDeg) * 3600 < 0.1,
                    "h = \(c.trueAltDeg)°, \(c.temperatureC) °C, \(c.pressureHPa) hPa")
        }
    }
}
