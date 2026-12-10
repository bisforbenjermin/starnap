import Foundation

/// What kind of thing a label refers to.
public enum SkyObjectKind: String, Sendable, Codable, CaseIterable {
    case star, planet, moon, sun, deepSky, constellation
    case satellite, spaceStation, rocketBody, debris
    case aircraft, helicopter, balloon, drone, bird
    case cloud, meteor
    case unknown
}

/// A candidate object from any provider (catalog, ephemeris, SGP4, ADS-B, CV, community),
/// expressed in the observer's sky at a given instant.
public struct SkyCandidate: Hashable, Sendable, Codable, Identifiable {
    /// Stable id, namespaced by source, e.g. "hip:11767", "norad:25544", "icao:a1b2c3", "cv:<uuid>".
    public var id: String
    public var kind: SkyObjectKind
    public var displayName: String
    public var position: Horizontal
    /// Distance from observer in meters when known (aircraft, satellites, moon). nil for stars.
    public var rangeMeters: Double?
    /// Visual magnitude when meaningful (stars, planets, lit satellites).
    public var magnitude: Double?
    /// 1-sigma positional uncertainty of this candidate on the sky.
    public var positionalUncertainty: SkyAngle
    public var provenance: Provenance

    public init(id: String, kind: SkyObjectKind, displayName: String, position: Horizontal,
                rangeMeters: Double? = nil, magnitude: Double? = nil,
                positionalUncertainty: SkyAngle, provenance: Provenance) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.position = position
        self.rangeMeters = rangeMeters
        self.magnitude = magnitude
        self.positionalUncertainty = positionalUncertainty
        self.provenance = provenance
    }
}

/// Anything that can list what is in the observer's sky at a time.
/// Implementations: star catalog, planet ephemeris, satellites, aircraft, sun/moon, community sightings.
public protocol SkyCandidateProvider: Sendable {
    /// Short machine name, used in provenance and logs (e.g. "hipparcos", "celestrak-sgp4").
    var sourceName: String { get }
    func candidates(for observer: Observer, at date: Date) async throws -> [SkyCandidate]
}
