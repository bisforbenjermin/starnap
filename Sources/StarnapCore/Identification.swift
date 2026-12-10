import Foundation

/// How an identification came about. Shown in the UI and written into sighting records.
public enum IdentificationStatus: String, Sendable, Codable, CaseIterable {
    /// Computed from catalogs/feeds only; nothing in the camera confirmed it (e.g. stars in daylight).
    case predicted
    /// A camera track was associated with a known object (catalog, SGP4, ADS-B). `trackID` is set.
    case matched
    /// A camera track explained only by its vision class (bird, cloud, balloon), with no catalog or
    /// feed object behind it. `id` is the `cv:` track id.
    case classified
    /// A camera track that nothing known explains. These are what get stamped and shared.
    case unidentified
}

/// The final answer for one thing in view: a label, plus all the evidence that produced it.
/// Several candidates (e.g. a CV track and the ISS from SGP4) may be fused into one Identification.
///
/// `confidence` is the calibrated probability that the label (`id` and `kind`) is correct for the
/// object at `position`, given all `evidence`. For `.predicted` labels, "correct" means the named
/// object really is in that direction within `positionalUncertainty`. For `.unidentified`, it is the
/// probability that a real, unexplained object is there (not a hot pixel, reflection or bird).
/// The combination rule and its calibration belong to P4b (see `Provenance` and ADR 0008).
public struct Identification: Hashable, Sendable, Codable, Identifiable {
    /// A runner-up explanation, for "why not X?" in the details sheet (P3d) and for reviewers.
    public struct Alternative: Hashable, Sendable, Codable {
        public var id: SkyObjectID
        public var kind: SkyObjectKind
        public var label: String
        /// Same scale as `Identification.confidence`.
        public var confidence: Double

        public init(id: SkyObjectID, kind: SkyObjectKind, label: String, confidence: Double) {
            self.id = id
            self.kind = kind
            self.label = label
            self.confidence = confidence
        }
    }

    /// The identified object's id (`norad:25544`), or the `cv:` track id when `.classified` / `.unidentified`.
    public var id: SkyObjectID
    public var kind: SkyObjectKind
    public var label: String
    public var status: IdentificationStatus
    /// Position of the label at `epoch`. When a detection is associated, this is the detection's
    /// direction (what was seen), not the prediction.
    public var position: Horizontal
    public var epoch: Date
    /// 1-sigma uncertainty of `position`, including pointing (heading) uncertainty.
    public var positionalUncertainty: SkyAngle
    public var angularVelocity: AngularVelocity?
    /// Combined, calibrated confidence in 0...1 (see the type documentation).
    public var confidence: Double
    /// All evidence, strongest first.
    public var evidence: [Provenance]
    /// Other explanations considered, most likely first. Empty when there were none.
    public var alternatives: [Alternative]
    /// The `cv:` track supporting this label, if the camera saw it.
    public var trackID: SkyObjectID?

    public init(id: SkyObjectID, kind: SkyObjectKind, label: String, status: IdentificationStatus,
                position: Horizontal, epoch: Date, positionalUncertainty: SkyAngle,
                angularVelocity: AngularVelocity? = nil, confidence: Double, evidence: [Provenance],
                alternatives: [Alternative] = [], trackID: SkyObjectID? = nil) {
        self.id = id
        self.kind = kind
        self.label = label
        self.status = status
        self.position = position
        self.epoch = epoch
        self.positionalUncertainty = positionalUncertainty
        self.angularVelocity = angularVelocity
        self.confidence = confidence
        self.evidence = evidence
        self.alternatives = alternatives
        self.trackID = trackID
    }

    /// True when nothing in any catalog or feed explains what was seen.
    public var isUnidentified: Bool { status == .unidentified }
}
