import Foundation
import Testing
@testable import Verification

@Suite("Canonical encoding")
struct VerificationTests {
    struct Sample: Codable { var b = 2; var a = "x"; var c = [3, 1] }

    @Test func sortedKeysAreDeterministic() throws {
        let one = try CanonicalEncoding.encode(Sample())
        let two = try CanonicalEncoding.encode(Sample())
        #expect(one == two)
        #expect(String(decoding: one, as: UTF8.self) == #"{"a":"x","b":2,"c":[3,1]}"#)
    }

    @Test(.disabled("P4c: freeze canonical form + cross-language test vectors (Tests/VerificationTests/vectors)"))
    func crossLanguageVectors() {}

    @Test(.disabled("P4c: hash chain detects any tampered, reordered or dropped entry"))
    func chainTamperDetection() {}
}
