import Foundation
import StarnapCore
import Verification

// Owner prompts: P4d (MAX: first-reporter stamps, corroboration scoring, Sybil resistance, privacy),
// P4e (MAX: triangulation from multiple observers), P4g (open aerial-object database).
//
// Threading: pure, synchronous computations over value types. They run on the backend (P1d) and in
// tests; on the phone only to preview a fix, never on the frame path. Positions here are geodetic
// WGS84 / ECEF / ENU per docs/COORDINATES.md; distances in meters.

/// One user's report of an unidentified object: a bearing from a place at a time.
public struct BearingObservation: Hashable, Sendable, Codable {
    public var recordHash: String          // links to the SightingRecord in the ledger
    public var observedAt: Date
    public var observer: Observer          // precision depends on what the user agreed to share
    public var direction: Horizontal
    public var directionUncertainty: SkyAngle
    public var timeUncertainty: TimeInterval

    public init(recordHash: String, observedAt: Date, observer: Observer, direction: Horizontal,
                directionUncertainty: SkyAngle, timeUncertainty: TimeInterval) {
        self.recordHash = recordHash
        self.observedAt = observedAt
        self.observer = observer
        self.direction = direction
        self.directionUncertainty = directionUncertainty
        self.timeUncertainty = timeUncertainty
    }
}

/// "I saw it first": the earliest anchored record in a cluster of matching reports.
public struct FirstReporterStamp: Hashable, Sendable, Codable {
    public var clusterID: UUID
    public var firstRecordHash: String
    public var reporterKey: String
    public var anchoredAt: Date?           // from the AnchorProof; nil while pending
    public var anchor: AnchorProof?

    public init(clusterID: UUID, firstRecordHash: String, reporterKey: String, anchoredAt: Date?, anchor: AnchorProof?) {
        self.clusterID = clusterID
        self.firstRecordHash = firstRecordHash
        self.reporterKey = reporterKey
        self.anchoredAt = anchoredAt
        self.anchor = anchor
    }
}

/// How believable a cluster of reports is. Rises with independent reporters, geometric diversity
/// of their positions (baseline / intersection angle), and consistency of the triangulated fix.
public struct CorroborationScore: Hashable, Sendable, Codable {
    public var independentReporters: Int
    /// Largest angle between any two lines of sight to the fix; ~0° means no depth information.
    public var maxIntersectionAngle: SkyAngle
    /// Residual of the triangulation fit, normalized by stated uncertainties (chi-square per dof).
    public var fitResidual: Double?
    /// 0...1. P4d defines the formula and freezes it with test vectors.
    public var score: Double

    public init(independentReporters: Int, maxIntersectionAngle: SkyAngle, fitResidual: Double?, score: Double) {
        self.independentReporters = independentReporters
        self.maxIntersectionAngle = maxIntersectionAngle
        self.fitResidual = fitResidual
        self.score = score
    }
}

/// Estimated 3-D position from two or more bearings.
public struct TriangulatedFix: Hashable, Sendable, Codable {
    public var latitude: SkyAngle
    public var longitude: SkyAngle
    public var heightMeters: Double
    /// 1-sigma error ellipsoid semi-axes, meters (largest first).
    public var uncertaintyMeters: [Double]
    public var epoch: Date
    /// For moving objects: estimated velocity in ENU m/s at the fix, if solvable.
    public var velocityENU: Vector3?

    public init(latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double, uncertaintyMeters: [Double],
                epoch: Date, velocityENU: Vector3?) {
        self.latitude = latitude
        self.longitude = longitude
        self.heightMeters = heightMeters
        self.uncertaintyMeters = uncertaintyMeters
        self.epoch = epoch
        self.velocityENU = velocityENU
    }
}

public protocol Triangulator: Sendable {
    /// Returns nil when geometry is too weak (e.g. all observers nearly collinear with the object).
    func fix(_ observations: [BearingObservation]) throws -> TriangulatedFix?
}
