import Testing
@testable import Pointing

@Suite("Pointing")
struct PointingTests {
    @Test(.disabled("P2a: replayed sensor log points at Polaris within heading uncertainty"))
    func replayedSensorLogPointsAtPolarisWithinHeadingUncertainty() {}

    @Test(.disabled("P2a: project then unproject round trips"))
    func projectThenUnprojectRoundTrips() {}

}
