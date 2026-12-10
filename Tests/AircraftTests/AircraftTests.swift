import Testing
@testable import Aircraft

@Suite("ADS-B")
struct AircraftTests {
    @Test(.disabled("P3c: dead reckoning to now within tolerance"))
    func deadReckoningToNowWithinTolerance() {}

    @Test(.disabled("P3c: stale reports are flagged with their data age"))
    func staleReportsAreFlaggedWithTheirDataAge() {}

}
