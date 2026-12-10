import Foundation
import StarnapCore

// Owner prompts: P3a (SGP4 + element fetch/cache), P3b (visibility, illumination, magnitude).
//
// Threading: propagation is pure and synchronous (call from the satellite provider's actor, off the
// frame path). Element-set fetching is async network I/O against the Starnap backend only.

/// A General Perturbations mean element set in CCSDS OMM form (CelesTrak / Space-Track JSON).
/// Do NOT model this as TLE lines: CelesTrak exhausted 5-digit catalog numbers in July 2026, and
/// classic TLEs cannot carry 6-digit NORAD ids. Phones never fetch these directly; the backend
/// pulls on the providers' schedules and serves a cached bundle (see docs/DATA_SOURCES.md).
public struct ElementSet: Hashable, Sendable, Codable {
    public var noradID: Int               // may exceed 99999; id is `norad:<noradID>` (SkyObjectID.norad)
    public var objectName: String
    public var objectID: String?          // international designator, e.g. "1998-067A"
    public var epoch: Date
    public var meanMotionRevPerDay: Double
    public var eccentricity: Double
    public var inclinationDeg: Double
    public var raanDeg: Double
    public var argOfPericenterDeg: Double
    public var meanAnomalyDeg: Double
    public var bstar: Double
    public var meanMotionDot: Double
    public var meanMotionDDot: Double
    /// Where and when we got it, for data-age display and provenance.
    public var source: String             // "celestrak-gp", "space-track-gp"
    public var fetchedAt: Date

    public init(noradID: Int, objectName: String, objectID: String?, epoch: Date, meanMotionRevPerDay: Double,
                eccentricity: Double, inclinationDeg: Double, raanDeg: Double, argOfPericenterDeg: Double,
                meanAnomalyDeg: Double, bstar: Double, meanMotionDot: Double, meanMotionDDot: Double,
                source: String, fetchedAt: Date) {
        self.noradID = noradID
        self.objectName = objectName
        self.objectID = objectID
        self.epoch = epoch
        self.meanMotionRevPerDay = meanMotionRevPerDay
        self.eccentricity = eccentricity
        self.inclinationDeg = inclinationDeg
        self.raanDeg = raanDeg
        self.argOfPericenterDeg = argOfPericenterDeg
        self.meanAnomalyDeg = meanAnomalyDeg
        self.bstar = bstar
        self.meanMotionDot = meanMotionDot
        self.meanMotionDDot = meanMotionDDot
        self.source = source
        self.fetchedAt = fetchedAt
    }
}

/// Position and velocity in the TEME frame (the frame SGP4 outputs), SI units.
public struct TEMEState: Hashable, Sendable, Codable {
    /// Meters. (SGP4 works in km internally; convert at this boundary.)
    public var positionMeters: Vector3
    /// Meters per second.
    public var velocityMetersPerSecond: Vector3

    public init(positionMeters: Vector3, velocityMetersPerSecond: Vector3) {
        self.positionMeters = positionMeters
        self.velocityMetersPerSecond = velocityMetersPerSecond
    }
}

/// SGP4/SDP4 propagation. Must reproduce Vallado's published test vectors (see P3a, T-002).
public protocol OrbitPropagator: Sendable {
    /// State in TEME at `date`. Throws for the documented SGP4 error cases (decayed, eccentricity
    /// out of range, etc.).
    func propagate(_ elements: ElementSet, to date: Date) throws -> TEMEState
}

/// Where element sets come from, with caching and staleness tracking. Phones use the backend bundle
/// (P1d/P3a); they never call CelesTrak or Space-Track directly.
public protocol ElementSetSource: Sendable {
    /// Element sets for a group (e.g. "visual", "stations", "starlink"), from cache when fresh.
    func elementSets(group: String) async throws -> [ElementSet]
}
