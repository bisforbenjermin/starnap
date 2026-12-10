import Foundation

/// The final answer for one thing in view: a label, plus all the evidence that produced it.
/// Several candidates (e.g. a CV blob and the ISS from SGP4) may be fused into one Identification.
public struct Identification: Hashable, Sendable, Codable, Identifiable {
    public var id: String
    public var kind: SkyObjectKind
    public var label: String
    public var position: Horizontal
    /// Combined, calibrated confidence in 0...1.
    public var confidence: Double
    /// All evidence, strongest first.
    public var evidence: [Provenance]
    /// True when nothing in any catalog explains what was seen. These are what get stamped and shared.
    public var isUnidentified: Bool

    public init(id: String, kind: SkyObjectKind, label: String, position: Horizontal,
                confidence: Double, evidence: [Provenance], isUnidentified: Bool) {
        self.id = id
        self.kind = kind
        self.label = label
        self.position = position
        self.confidence = confidence
        self.evidence = evidence
        self.isUnidentified = isUnidentified
    }
}
