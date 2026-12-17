import Testing
@testable import Satellites

/// Spec for T-012: SGP4 plus the P1b frames reproduce the P1b satellite fixture
/// (`Tests/EphemerisTests/Fixtures/satellites_altaz.json`, from python-sgp4 2.27 and Skyfield 1.55).
@Suite("SGP4 end to end")
struct EndToEndTests {
    @Test(.disabled("T-012: SGP4 reproduces the P1b satellite fixture (TEME within 2 mm and 2e-9 km/s, alt/az within 0.005 arcsec)"))
    func sgp4ReproducesP1bSatelliteFixture() {}
}
