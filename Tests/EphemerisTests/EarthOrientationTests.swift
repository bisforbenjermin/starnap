import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// IAU 2006 precession, IAU 2000B nutation (20 terms), ERA, GMST and GAST against ERFA
/// (erfa.era00, gmst06, gst06a, obl06, nut06a, pmat06, pnm06a) and Skyfield's GMST 1982.
@Suite("Earth orientation vs ERFA")
struct EarthOrientationTests {
    struct Pair {
        let reference: EarthOrientationCase
        let computed: EarthOrientation
    }

    func pairs() throws -> [Pair] {
        let cases = try Fixtures.load("earth_orientation.json", as: FixtureFile<EphemerisVectorHeader, EarthOrientationCase>.self)
            .cases
        let scales = try Fixtures.load("timescales.json", as: TimeScaleFile.self).cases
        #expect(cases.count == 8)
        return try cases.map { c in
            let time = try #require(scales.first { $0.scales.utc == c.utc }).scales.astroTime
            // The reference was evaluated at exactly these Julian dates.
            #expect(time.jdTT == c.jdTT && time.jdUT1 == c.jdUT1, "\(c.utc)")
            return Pair(reference: c, computed: EarthOrientation(time: time))
        }
    }

    @Test func rotationAnglesMatchERFA() throws {
        var residuals = Residuals()
        for p in try pairs() {
            let c = p.reference, e = p.computed
            let era = abs(angleDifference(e.earthRotationAngle.radians, c.era))
            let gmst = abs(angleDifference(e.greenwichMeanSiderealTime.radians, c.gmst06))
            let gmst82 = abs(angleDifference(e.gmst1982.radians, c.gmst82))
            // 20-term IAU 2000B series vs full IAU 2000A: measured ≤ 0.024″ (docs/COORDINATES.md §3).
            let gast = abs(SkyAngle(radians: angleDifference(e.greenwichApparentSiderealTime.radians, c.gast06a)).arcseconds)
            residuals.record("ERA rad", era)
            residuals.record("GMST06 rad", gmst)
            residuals.record("GMST82 rad", gmst82)
            residuals.record("GAST arcsec", gast)
            #expect(era < 1e-11, "ERA \(c.utc)")
            #expect(gmst < 1e-11, "GMST06 \(c.utc)")
            #expect(gmst82 < 1e-10, "GMST82 \(c.utc)")
            #expect(gast < 0.05, "GAST \(c.utc)")
        }
        residuals.report("Earth rotation vs ERFA")
    }

    @Test func obliquityAndNutationMatchERFA() throws {
        var residuals = Residuals()
        for p in try pairs() {
            let c = p.reference, e = p.computed
            let dpsi = abs(SkyAngle(radians: e.nutationInLongitude.radians - c.dpsi).arcseconds)
            let deps = abs(SkyAngle(radians: e.nutationInObliquity.radians - c.deps).arcseconds)
            residuals.record("obliquity rad", abs(e.meanObliquity.radians - c.meanObliquity))
            residuals.record("Δψ arcsec", dpsi)
            residuals.record("Δε arcsec", deps)
            #expect(abs(e.meanObliquity.radians - c.meanObliquity) < 1e-12, "obliquity \(c.utc)")
            #expect(dpsi < 0.05, "Δψ \(c.utc)")
            #expect(deps < 0.02, "Δε \(c.utc)")
        }
        residuals.report("Nutation vs ERFA nut06a")
    }

    @Test func precessionMatricesMatchERFA() throws {
        for p in try pairs() {
            let c = p.reference, e = p.computed
            let bp = zip(e.biasPrecession.rows.joined(), c.biasPrecession.joined()).map { abs($0 - $1) }.max() ?? 1
            let npb = zip(e.biasPrecessionNutation.rows.joined(), c.biasPrecessionNutation.joined())
                .map { abs($0 - $1) }.max() ?? 1
            print("matrices vs ERFA at \(c.utc): pmat06 \(bp), pnm06a \(npb)")
            #expect(bp < 5e-11, "pmat06 \(c.utc): \(bp)")
            #expect(npb < 2.5e-7, "pnm06a \(c.utc): \(npb)")
        }
    }

    @Test func celestialToTerrestrialIsAProperRotation() throws {
        for p in try pairs() {
            let m = p.computed.celestialToTerrestrial
            let product = m * m.transposed
            let identity = Matrix3.identity
            let error = zip(product.rows.joined(), identity.rows.joined()).map { abs($0 - $1) }.max() ?? 1
            #expect(error < 1e-14)
            // Right-handed: x × y = z for the rotated axes.
            let x = m * Vector3(1, 0, 0), y = m * Vector3(0, 1, 0), z = m * Vector3(0, 0, 1)
            #expect((x.cross(y) - z).length < 1e-14)
        }
    }
}
