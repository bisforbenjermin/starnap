import Foundation
import Testing
import Detection

@Suite("Detection JSON")
struct DetectionCodableTests {
    private func sample() -> DetectedObject {
        DetectedObject(
            id: UUID(), label: "ISS", kind: .spaceStation, confidence: 0.92,
            boundingBox: .init(x: 0.1, y: 0.2, width: 0.3, height: 0.4),
            timestamp: Date(timeIntervalSince1970: 1_800_000_000), model: "test", instrumentalMagnitude: -2.5
        )
    }

    @Test func fullDetectedObjectRoundTripsThroughJSON() throws {
        let original = sample()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(DetectedObject.self, from: data) == original)
    }

    @Test func minimalDetectedObjectRoundTripsThroughJSON() throws {
        var original = sample()
        original.instrumentalMagnitude = nil
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(DetectedObject.self, from: data) == original)
    }
}
