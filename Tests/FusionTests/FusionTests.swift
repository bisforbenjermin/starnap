import Testing
@testable import Fusion

@Suite("Fusion")
struct FusionTests {
    @Test(.disabled("P4b: ISS detection associates with SGP4 candidate"))
    func iSSDetectionAssociatesWithSGP4Candidate() {}

    @Test(.disabled("P4b: unexplained point light is flagged unidentified"))
    func unexplainedPointLightIsFlaggedUnidentified() {}

}
