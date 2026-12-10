import Foundation

/// One piece of evidence: why we believe something. Every label on screen carries at least one,
/// and every sighting record written to the verifiable log embeds them (docs/VERIFICATION.md).
///
/// ## What `confidence` means (frozen by P1a, ADR 0008)
/// Each piece of evidence makes one claim: *"an object that is `subject` is at the position this
/// evidence reports"*. For `.visionDetection` the claim is *"a real object of the detected class is at
/// this position"* (subject is the `cv:` track). `confidence` is the probability that this claim is
/// true **given this evidence alone**, on a 0...1 scale.
///
/// - It is a probability, not a score: 0.9 means "wrong about 1 time in 10 in situations like this".
/// - It is *calibrated* only when `calibration` names the calibration run that makes it so
///   (P3d per-source formulas, P4b reliability fitting). `calibration == nil` means a documented
///   heuristic, and the UI must say "uncalibrated".
/// - Pieces of evidence are **not independent** in general (two feeds relaying the same ADS-B
///   report, two frames of the same track). Combining them into `Identification.confidence` is
///   P4b's job; nobody may multiply raw confidences.
/// - `.aiReasoning` evidence never raises a combined confidence (`countsTowardConfidence == false`).
/// - `.communityReport` evidence supports that *something* was there, never what it was.
public struct Provenance: Hashable, Sendable, Codable {
    public enum Method: String, Sendable, Codable, CaseIterable {
        case catalogMatch        // static catalog (stars, deep sky)
        case ephemeris           // computed sun/moon/planet position
        case orbitPropagation    // SGP4 from a GP element set (OMM)
        case transponder         // ADS-B / MLAT position report
        case visionDetection     // on-device CV model or point-source detector
        case aiReasoning         // LLM or heuristic explanation layered on top of evidence
        case communityReport     // other users' sightings
        case userAnnotation      // the user said so
    }

    /// The identity this evidence speaks about, e.g. `norad:25544` for an SGP4 prediction,
    /// `cv:<uuid>` for a camera track, `hip:11767` for a catalog star.
    public var subject: SkyObjectID
    public var method: Method
    /// Dataset or model and its version, e.g. "hipparcos-2007", "celestrak-gp@2026-12-10T06:00Z",
    /// "yolox-sky-v3@<sha>". Enough to fetch the exact same input again.
    public var source: String
    /// When the underlying data was produced (OMM epoch, ADS-B position time, catalog epoch,
    /// camera frame capture time). nil only when no such time exists.
    public var dataTimestamp: Date?
    /// 0...1, see the type documentation. Values outside 0...1 are a bug.
    public var confidence: Double
    /// Id of the calibration that makes `confidence` a calibrated probability, e.g.
    /// "p3d-sgp4-age-v1" or "p4b-replay-2027-01". nil = uncalibrated heuristic.
    public var calibration: String?
    /// Angular distance between where this evidence puts the object and the position of the
    /// label it supports (e.g. SGP4 prediction vs. associated detection). nil when not associated.
    public var residual: SkyAngle?
    /// License of the underlying data: an SPDX id ("CC-BY-4.0", "CC0-1.0") or a `LicenseRef-...`
    /// listed in docs/DATA_SOURCES.md. nil = unknown, which the open database treats as
    /// "do not redistribute".
    public var license: String?
    /// Human-readable one-liner shown in tap-for-details, e.g. "Matched HIP 11767 within 0.2°".
    public var rationale: String

    public init(subject: SkyObjectID, method: Method, source: String, dataTimestamp: Date?,
                confidence: Double, rationale: String, calibration: String? = nil,
                residual: SkyAngle? = nil, license: String? = nil) {
        self.subject = subject
        self.method = method
        self.source = source
        self.dataTimestamp = dataTimestamp
        self.confidence = confidence
        self.rationale = rationale
        self.calibration = calibration
        self.residual = residual
        self.license = license
    }

    /// Age of the underlying data at `date`.
    public func dataAge(at date: Date) -> TimeInterval? {
        dataTimestamp.map { date.timeIntervalSince($0) }
    }

    /// Whether a combiner may let this evidence increase `Identification.confidence`.
    /// AI reasoning explains evidence; it is never evidence of identity on its own.
    public var countsTowardConfidence: Bool { method != .aiReasoning }

    /// True when `confidence` is backed by a named calibration.
    public var isCalibrated: Bool { calibration != nil }
}
