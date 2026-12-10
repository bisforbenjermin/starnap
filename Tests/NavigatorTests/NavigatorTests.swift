import Testing
@testable import Navigator

@Suite("Navigator")
struct NavigatorTests {
    @Test(.disabled("P2d: offscreen arrow points the right way for all eight compass sectors"))
    func offscreenArrowPointsTheRightWayForAllEightCompassSectors() {}

    @Test(.disabled("P2d: search finds Jupiter by name"))
    func searchFindsJupiterByName() {}

}
