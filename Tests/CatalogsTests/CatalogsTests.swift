import Testing
@testable import Catalogs

@Suite("Star catalog")
struct CatalogsTests {
    @Test(.disabled("P2b: frustum query returns Polaris near the north celestial pole"))
    func frustumQueryReturnsPolarisNearTheNorthCelestialPole() {}

    @Test(.disabled("P2b: query of 60 degree field under 5 ms on reference data"))
    func queryOf60DegreeFieldUnder5MsOnReferenceData() {}

}
