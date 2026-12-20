import Foundation
import StarnapCore
import Testing
@testable import Catalogs

@Suite("Star catalog")
struct CatalogsTests {
    @Test(.disabled("P2b: frustum query returns Polaris near the north celestial pole"))
    func frustumQueryReturnsPolarisNearTheNorthCelestialPole() {}

    @Test(.disabled("P2b: query of 60 degree field under 5 ms on reference data"))
    func queryOf60DegreeFieldUnder5MsOnReferenceData() {}

    private func sample() throws -> StarRecord {
        StarRecord(
            id: try #require(SkyObjectID.hip(11767)), properName: "Polaris", bayer: "α UMi",
            astrometry: .init(
                position: .init(rightAscension: .init(degrees: 38), declination: .init(degrees: 89), frame: .icrs),
                epochJulianYear: 1991.25, properMotionRAcosDecMasPerYear: 44.2, properMotionDecMasPerYear: -11.7,
                parallaxMas: 7.5, radialVelocityKmPerSecond: -16.2
            ),
            magnitude: 1.9, colorIndexBV: 0.6
        )
    }

    @Test func fullStarRecordRoundTripsThroughJSON() throws {
        let original = try sample()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(StarRecord.self, from: data) == original)
    }

    @Test func minimalStarRecordRoundTripsThroughJSON() throws {
        var original = try sample()
        original.properName = nil
        original.bayer = nil
        original.astrometry.parallaxMas = nil
        original.astrometry.radialVelocityKmPerSecond = nil
        original.colorIndexBV = nil
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(StarRecord.self, from: data) == original)
    }
}
