import Foundation
import StarnapCore
import Testing
@testable import Catalogs

private let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
private let fixtures = root.appendingPathComponent("Tests/CatalogFixtures")
private let hipparcos = root.appendingPathComponent("Data/generated/hipparcos/stars.bin")

/// Loaded once: decoding 26,000 stars per test would only slow the suite down.
private let synthetic = Result {
    try BinaryStarCatalog(data: Data(contentsOf: fixtures.appendingPathComponent("stars.bin")))
}

private func at(_ ra: Double, _ dec: Double) -> Equatorial {
    Equatorial(rightAscension: SkyAngle(degrees: ra), declination: SkyAngle(degrees: dec), frame: .icrs)
}

private struct Query: Decodable {
    var ra: Double, dec: Double, radius: Double, limit: Double
    var hip: [Int]
}

@Suite("Binary star catalog")
struct BinaryStarCatalogTests {
    @Test func headerDescribesTheDataset() throws {
        let catalog = try synthetic.get()
        #expect(catalog.name == "synthetic-v1")
        #expect(catalog.license == "CC0-1.0")
        #expect(catalog.isSynthetic)
        #expect(!catalog.isNonCommercial)
        #expect(catalog.count == 26000)
        #expect(catalog.epochJulianYear == 1991.25)
    }

    @Test func repeatedAliasOnOneStar() throws {
        // One-zone v1 bundle from build_catalog.encode with name "α Tst" and Bayer "Α TST".
        let data = try #require(Data(base64Encoded:
            "U1RBUk5BUEMBAAAAqKMGXAEAAAABAAAAAgAAABgAAAAAAAAAAECfQAEAAAAGAAAAAQAAAAAAAAAAAAAA" +
            "AAAAAAAAAAACAAAAAAAAAAEAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAIDoAwCA" +
            "obsNAAoAAAARAAAAAHRlc3QAQ0MwAM6xIFRzdADOkSBUU1QA"
        ))
        let catalog = try BinaryStarCatalog(data: data)
        #expect(catalog.star(named: "α tst")?.id == SkyObjectID.hip(900001))
        #expect(catalog.star(named: "hip:900001")?.properName == "α Tst")
    }

    @Test func everyFieldSurvivesTheRoundTrip() throws {
        let star = try #require(try synthetic.get().star(named: "testaris borealis"))
        #expect(star.id == SkyObjectID.hip(900001))
        #expect(star.bayer == "α Tst")
        #expect(star.magnitude == 1.98)
        #expect(star.colorIndexBV == 0.636)
        #expect(abs(star.astrometry.position.rightAscension.degrees - 37.95) < 1e-12)
        #expect(abs(star.astrometry.position.declination.degrees - 89.26) < 1e-12)
        #expect(star.astrometry.properMotionRAcosDecMasPerYear == 44.48)
        #expect(star.astrometry.properMotionDecMasPerYear == -11.85)
        #expect(star.astrometry.parallaxMas == 7.54)
        #expect(star.astrometry.radialVelocityKmPerSecond == -16.4)
    }

    @Test func missingValuesStayMissing() throws {
        let star = try #require(try synthetic.get().star(named: "Exact North"))
        #expect(star.bayer == nil)
        #expect(star.colorIndexBV == nil)
        #expect(star.astrometry.parallaxMas == nil)
        #expect(star.astrometry.radialVelocityKmPerSecond == nil)
    }

    @Test(arguments: ["α Tst", "Α TST", "HIP 900001", "hip900001", "hip:900001", " 900001 "])
    func lookupAcceptsUsualSpellings(query: String) throws {
        #expect(try synthetic.get().star(named: query)?.properName == "Testaris Borealis")
    }

    @Test(arguments: ["", "hip", "Nibiru", "0900001"])
    func lookupRejectsUnknownNames(query: String) throws {
        #expect(try synthetic.get().star(named: query) == nil)
    }

    /// Expected ids come from the Python builder's haversine full scan, not from this reader.
    @Test func queriesMatchTheIndependentFullScan() throws {
        let catalog = try synthetic.get()
        let data = try Data(contentsOf: fixtures.appendingPathComponent("queries.json"))
        let queries = try JSONDecoder().decode([Query].self, from: data)
        #expect(queries.count >= 15)
        for query in queries {
            let found = catalog.stars(near: at(query.ra, query.dec), radius: SkyAngle(degrees: query.radius),
                                      magnitudeLimit: query.limit)
            #expect(Set(found.map(\.id)) == Set(query.hip.compactMap(SkyObjectID.hip)), "\(query.ra) \(query.dec)")
            #expect(found.count == query.hip.count)
        }
    }

    @Test func indexAgreesWithAFullScanAcrossTheSky() throws {
        let catalog = try synthetic.get()
        for step in 0..<60 {
            let center = at(Double(step) * 47.3, Double(step) * 3.05 - 90)
            let radius = SkyAngle(degrees: Double(step % 7) * 6 + 0.5)
            let scan = catalog.records.filter { star in
                let position = star.astrometry.position
                let cosine = sin(center.declination.radians) * sin(position.declination.radians)
                    + cos(center.declination.radians) * cos(position.declination.radians)
                    * cos(center.rightAscension.radians - position.rightAscension.radians)
                return star.magnitude < 5.5 && acos(min(1, max(-1, cosine))) <= radius.radians
            }
            let found = catalog.stars(near: center, radius: radius, magnitudeLimit: 5.5)
            #expect(Set(found.map(\.id)) == Set(scan.map(\.id)), "step \(step)")
        }
    }

    @Test func invalidQueriesReturnNoStars() throws {
        let catalog = try synthetic.get()
        for center in [at(0, -100), at(0, 91), at(.nan, 0), at(0, .infinity)] {
            #expect(catalog.stars(near: center, radius: SkyAngle(degrees: 2), magnitudeLimit: 10).isEmpty)
        }
        #expect(catalog.stars(near: at(0, 0), radius: SkyAngle(degrees: 180), magnitudeLimit: .nan).isEmpty)
    }

    @Test func magnitudeLimitExcludesStarsExactlyAtIt() throws {
        let found = try synthetic.get().stars(near: at(180.1, -10), radius: SkyAngle(degrees: 0.2), magnitudeLimit: 6)
        let names = found.compactMap(\.properName)
        #expect(names.contains("Limit Inside"))
        #expect(!names.contains("Limit Exact"))
        #expect(!names.contains("Limit Outside"))
    }

    @Test func missingBundleIsReportedAsUnavailable() async {
        await #expect(throws: StarCatalogError.unavailable("none.bin")) {
            try await BinaryStarCatalog.load(contentsOf: fixtures.appendingPathComponent("none.bin"))
        }
    }

    @Test func damagedBundlesAreRejected() throws {
        let good = try Data(contentsOf: fixtures.appendingPathComponent("stars.bin"))
        #expect(throws: StarCatalogError.corrupt("not a star bundle")) { try BinaryStarCatalog(data: Data()) }
        #expect(throws: StarCatalogError.corrupt("length does not match the header")) {
            try BinaryStarCatalog(data: good.dropLast())
        }
        var flipped = good
        flipped[good.count / 2] ^= 1
        #expect(throws: StarCatalogError.corrupt("checksum")) { try BinaryStarCatalog(data: flipped) }
        var newer = good
        newer[8] = 2
        #expect(throws: StarCatalogError.unsupportedVersion(2)) { try BinaryStarCatalog(data: newer) }
    }

    /// CPU time of this thread, so other suites running in parallel cannot fail the test.
    @Test func sixtyDegreeFieldTakesUnderFiveMilliseconds() throws {
        let catalog = try synthetic.get()
        var times: [Double] = []
        var found = 0
        for step in 0..<100 {
            let start = threadNanoseconds()
            found += catalog.stars(near: at(Double(step) * 3.6, Double(step) - 50), radius: SkyAngle(degrees: 30),
                                   magnitudeLimit: 7.6).count
            times.append(Double(threadNanoseconds() - start) / 1e6)
        }
        times.sort()
        print("60 degree field: median \(times[50]) ms, p95 \(times[95]) ms, \(found / 100) stars")
        #expect(found / 100 > 1000)
        #expect(times[95] < 5)
    }

    /// Runs only where someone has built the evaluation bundle, which CI must not do (CC BY-NC data).
    @Test(.enabled(if: FileManager.default.fileExists(atPath: hipparcos.path), "no Hipparcos evaluation bundle"))
    func realCatalogFindsPolarisNearTheNorthCelestialPole() async throws {
        let catalog = try await BinaryStarCatalog.load(contentsOf: hipparcos)
        #expect(catalog.isNonCommercial)
        let found = catalog.stars(near: at(0, 90), radius: SkyAngle(degrees: 1), magnitudeLimit: 3)
        #expect(found.map(\.id) == [SkyObjectID.hip(11767)])
        #expect(found.first?.properName == "Polaris")
        #expect(catalog.star(named: "α UMi")?.id == SkyObjectID.hip(11767))
    }
}

private func threadNanoseconds() -> Int {
    var time = timespec()
    clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
    return time.tv_sec * 1_000_000_000 + time.tv_nsec
}
