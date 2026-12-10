import Foundation
import Testing
@testable import StarnapCore

@Suite("StarnapCore basics")
struct StarnapCoreTests {
    @Test func degreesRoundTrip() {
        let a = SkyAngle(degrees: 123.456)
        #expect(abs(a.degrees - 123.456) < 1e-12)
    }

    @Test func normalizationWrapsNegative() {
        let a = SkyAngle(degrees: -90).normalized
        #expect(abs(a.degrees - 270) < 1e-9)
    }

    @Test func crossProductIsRightHanded() {
        let z = Vector3(1, 0, 0).cross(Vector3(0, 1, 0))
        #expect(z == Vector3(0, 0, 1))
    }

    @Test func dataAge() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let p = Provenance(method: .orbitPropagation, source: "test", dataTimestamp: t0, confidence: 0.9, rationale: "")
        #expect(p.dataAge(at: Date(timeIntervalSince1970: 1_060)) == 60)
    }
}
