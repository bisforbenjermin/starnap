import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// T-001's grid, `Fixtures/bodies_altaz.json`: written by a different generator and contributor
/// (`Tools/fixtures/generate.py`: Skyfield 1.49, JPL DE440s, Hipparcos J1991.25 astrometry from
/// `Tools/fixtures/stars.csv`), so it also checks the parts the P1b fixtures share with this code:
/// the ephemeris (DE440s here, DE421 there), the catalog epoch and the generator itself.
struct GridHeader: Decodable {
    let skyfield: String, ephemeris: String, timescaleData: String

    enum CodingKeys: String, CodingKey {
        case skyfield, ephemeris, timescaleData = "timescale_data"
    }
}

struct GridCase: Decodable {
    let site: String, utc: String, body: String, name: String
    let azDeg: Double, altGeometricDeg: Double, altRefractedDeg: Double, distanceKm: Double?

    enum CodingKeys: String, CodingKey {
        case site, utc, body, name, azDeg = "az_deg", altGeometricDeg = "alt_geometric_deg"
        case altRefractedDeg = "alt_refracted_deg", distanceKm = "distance_km"
    }

    var geometric: Horizontal {
        Horizontal(azimuth: SkyAngle(degrees: azDeg), altitude: SkyAngle(degrees: altGeometricDeg), refracted: false)
    }
    var refracted: Horizontal {
        Horizontal(azimuth: SkyAngle(degrees: azDeg), altitude: SkyAngle(degrees: altRefractedDeg), refracted: true)
    }
}

/// `Tools/fixtures/stars.csv` keyed "hip:<id>": ICRS at J1991.25, pmRA already times cos(dec), no
/// radial velocity (as T-001's generator passes it to Skyfield).
func hipparcosStars() throws -> [String: CatalogAstrometry] {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../Tools/fixtures/stars.csv").standardized
    var rows = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
    let columns = rows.removeFirst().split(separator: ",").map(String.init)
    var stars: [String: CatalogAstrometry] = [:]
    for row in rows {
        let fields = Dictionary(uniqueKeysWithValues: zip(columns, row.split(separator: ",").map(String.init)))
        func number(_ key: String) throws -> Double { try #require(Double(fields[key] ?? ""), "\(key) in \(row)") }
        stars["hip:" + (try #require(fields["hip"]))] = CatalogAstrometry(
            position: Equatorial(rightAscension: SkyAngle(degrees: try number("ra_deg")),
                                 declination: SkyAngle(degrees: try number("dec_deg")), frame: .icrs),
            epochJulianYear: 1991.25, properMotionRAcosDecMasPerYear: try number("pmra_mas_yr"),
            properMotionDecMasPerYear: try number("pmdec_mas_yr"), parallaxMas: try number("parallax_mas"))
    }
    return stars
}

@Suite("Independent grid (T-001)")
struct IndependentGridTests {
    /// Up to the end of the reference's UT1 table (header `timescale_data`) both sides use IERS values,
    /// 6 ms apart at most, and the residuals (≤ 0.2″; ≤ 0.3 ppm in distance, DE421 vs DE440s) test the
    /// reduction. After it Skyfield 1.49 extrapolates UT1 with its ΔT model, 0.06 s to 1.7 s from the
    /// UT1 of the P1b fixtures (newer IERS data and ΔT model): 26″ by 2035 and 2 ppm in the Moon's
    /// topocentric distance, so those instants are held to the 1′ acceptance only.
    @Test func matchesSkyfieldDE440sGrid() throws {
        let grid = try Fixtures.load("bodies_altaz.json", as: FixtureFile<GridHeader, GridCase>.self)
        // Same six sites and eight instants (Tools/fixtures/README.md); the P1b header carries them.
        let shared = try Fixtures.load("stars_altaz.json", as: FixtureFile<AltAzHeader, AltAzCase>.self).header
        let stars = try hipparcosStars()
        let ephemeris = try EphemerisVectorTests.ephemeris.get()
        let transformer = StandardFrameTransformer()
        #expect(grid.cases.count == 1_920)
        #expect(stars.count == 31)
        var residuals = Residuals()
        for c in grid.cases {
            let observer = try #require(shared.sites[c.site]).observer
            let time = try #require(shared.timescales[c.utc]).astroTime
            let inTable = c.utc < grid.header.timescaleData
            let regime = inTable ? "UT1 from IERS" : "UT1 extrapolated"
            let tolerance = inTable ? 0.5 : 60, distanceTolerance = inTable ? 1e-6 : 5e-6
            let label = "\(c.name) at \(c.site) \(c.utc)"
            let geometric: Horizontal, refracted: Horizontal
            if let star = stars[c.body] {
                geometric = transformer.horizontal(of: star, observer: observer, time: time, atmosphere: nil)
                refracted = transformer.horizontal(of: star, observer: observer, time: time, atmosphere: fixtureAtmosphere)
                residuals.record("\(regime): stars", arcseconds(geometric, c.geometric))
            } else {
                let body = try #require(SolarSystemBody(rawValue: c.body), "\(c.body)")
                let frame = TopocentricFrame(observer: observer, time: time)
                let state = try ephemeris.state(of: body, frame: frame, atmosphere: nil)
                geometric = state.horizontal
                refracted = try ephemeris.state(of: body, frame: frame, atmosphere: fixtureAtmosphere).horizontal
                let distanceKm = try #require(state.rangeMeters) / 1000
                let relative = abs(distanceKm - (try #require(c.distanceKm))) / distanceKm
                residuals.record("\(regime): bodies", arcseconds(geometric, c.geometric))
                residuals.record("\(regime): distance ppm", relative * 1e6)
                #expect(relative < distanceTolerance, "\(label) distance")
            }
            #expect(arcseconds(geometric, c.geometric) < tolerance, "\(label)")
            // Skyfield applies no refraction below −1° true altitude; Starnap tapers there (§9).
            guard c.altGeometricDeg >= -1 else { continue }
            residuals.record("\(regime): refracted", arcseconds(refracted, c.refracted))
            #expect(arcseconds(refracted, c.refracted) < tolerance, "\(label) refracted")
        }
        residuals.report("T-001 grid (\(grid.header.ephemeris), Skyfield \(grid.header.skyfield), UT1 table to "
                         + "\(grid.header.timescaleData)) vs Starnap, arcsec")
    }
}
