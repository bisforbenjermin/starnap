import Foundation

/// Why we believe something. Every label on screen carries one of these, and every sighting record
/// written to the verifiable log embeds them. See docs/VERIFICATION.md.
public struct Provenance: Hashable, Sendable, Codable {
    public enum Method: String, Sendable, Codable {
        case catalogMatch        // static catalog (stars, deep sky)
        case ephemeris           // computed sun/moon/planet position
        case orbitPropagation    // SGP4 from a TLE / GP element set
        case transponder         // ADS-B / MLAT position report
        case visionDetection     // on-device CV model
        case aiReasoning         // LLM or heuristic explanation layered on top of evidence
        case communityReport     // other users' sightings
        case userAnnotation      // the user said so
    }

    public var method: Method
    /// Dataset or model and its version, e.g. "hipparcos-2007", "celestrak-gp@2026-12-10T06:00Z", "yolox-sky-v3".
    public var source: String
    /// When the underlying data was produced (TLE epoch, ADS-B report time, catalog epoch).
    public var dataTimestamp: Date?
    /// 0...1. Calibrated probability that the label is correct, not a vibe. Prompt 3d/4b own calibration.
    public var confidence: Double
    /// Human-readable one-liner shown in tap-for-details, e.g. "Matched HIP 11767 within 0.2°".
    public var rationale: String

    public init(method: Method, source: String, dataTimestamp: Date?, confidence: Double, rationale: String) {
        self.method = method
        self.source = source
        self.dataTimestamp = dataTimestamp
        self.confidence = confidence
        self.rationale = rationale
    }

    /// Age of the underlying data at `date`.
    public func dataAge(at date: Date) -> TimeInterval? {
        dataTimestamp.map { date.timeIntervalSince($0) }
    }
}
