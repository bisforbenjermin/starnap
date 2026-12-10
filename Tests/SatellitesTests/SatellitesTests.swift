import Testing
@testable import Satellites

@Suite("SGP4")
struct SatellitesTests {
    @Test(.disabled("P3a: reproduces Vallado SGP4 verification vectors within 1e-6 km"))
    func reproducesValladoSGP4VerificationVectorsWithin1e6Km() {}

    @Test(.disabled("P3b: ISS visible pass predicted against fixture"))
    func iSSVisiblePassPredictedAgainstFixture() {}

}
