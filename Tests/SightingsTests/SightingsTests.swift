import Testing
@testable import Sightings

@Suite("Sightings")
struct SightingsTests {
    @Test(.disabled("P4e: two observer triangulation recovers synthetic aircraft within error ellipse"))
    func twoObserverTriangulationRecoversSyntheticAircraftWithinErrorEllipse() {}

    @Test(.disabled("P4d: corroboration score rises with independent geometrically diverse reporters"))
    func corroborationScoreRisesWithIndependentGeometricallyDiverseReporters() {}

    @Test(.disabled("P4d: first reporter stamp picks earliest anchored record"))
    func firstReporterStampPicksEarliestAnchoredRecord() {}

}
