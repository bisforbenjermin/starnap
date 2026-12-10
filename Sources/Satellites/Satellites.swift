import Foundation
import StarnapCore

// Owner prompts: P3a (SGP4 + element fetch/cache), P3b (visibility, illumination, magnitude).

/// A General Perturbations mean element set in CCSDS OMM form (CelesTrak / Space-Track JSON).
/// Do NOT model this as TLE lines: CelesTrak exhausted 5-digit catalog numbers in July 2026, and
/// classic TLEs cannot carry 6-digit NORAD ids. Phones never fetch these directly; the backend
/// pulls on the providers' schedules and serves a cached bundle (see docs/DATA_SOURCES.md).
public struct ElementSet: Hashable, Sendable, Codable {
    public var noradID: Int               // may exceed 99999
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

/// SGP4/SDP4 propagation. Must reproduce Vallado's published test vectors (see P3a).
public protocol OrbitPropagator: Sendable {
    /// Position (km) and velocity (km/s) in TEME at `date`.
    func propagate(_ elements: ElementSet, to date: Date) throws -> (position: Vector3, velocity: Vector3)
}

/// Where element sets come from, with caching and staleness tracking.
public protocol ElementSetSource: Sendable {
    func elementSets(group: String) async throws -> [ElementSet]
}
