import Foundation

/// What kind of thing a label refers to.
public enum SkyObjectKind: String, Sendable, Codable, CaseIterable {
    case star, planet, moon, sun, deepSky, constellation
    case satellite, spaceStation, rocketBody, debris
    case aircraft, helicopter, balloon, drone, bird
    case cloud, meteor
    case unknown
}

/// Whether a computed object should actually be visible to the user right now.
/// Set by the provider (P2b: daylight, limiting magnitude; P3b: Earth shadow, satellite magnitude).
public enum ExpectedVisibility: String, Sendable, Codable, CaseIterable {
    /// Above the horizon and bright enough for the eye or camera under current conditions.
    case visible
    /// Near the limiting magnitude, entering/leaving shadow, or low in twilight: "may be too faint".
    case marginal
    /// Computed position only: daylight, in Earth's shadow, or far too faint. Styled as "not visible".
    case notVisible
    /// Provider cannot tell (e.g. satellite with no magnitude data).
    case unknown
}

/// A candidate object from any provider (catalog, ephemeris, SGP4, ADS-B, community),
/// expressed in the observer's sky at the instant `epoch`.
///
/// Positions are topocentric `Horizontal` (azimuth from TRUE north). Providers compute candidates
/// off the frame path; the frame path extrapolates them to the display time using
/// `angularVelocity` (docs/ARCHITECTURE.md, "Per-frame data flow").
public struct SkyCandidate: Hashable, Sendable, Codable, Identifiable {
    /// Stable namespaced id, e.g. `hip:11767`, `norad:25544`, `icao:a1b2c3`.
    public var id: SkyObjectID
    public var kind: SkyObjectKind
    public var displayName: String
    /// Apparent position at `epoch`. Refracted when the provider applied refraction (see `Horizontal.refracted`).
    public var position: Horizontal
    /// The instant `position` and `angularVelocity` refer to.
    public var epoch: Date
    /// Apparent motion at `epoch`. Required for anything that moves more than 1 arcminute between
    /// provider refreshes (satellites, aircraft). nil = treat as fixed until the next refresh.
    public var angularVelocity: AngularVelocity?
    /// Distance from observer in meters when known (aircraft, satellites, Sun, Moon, planets). nil for stars.
    public var rangeMeters: Double?
    /// Visual magnitude when meaningful (stars, planets, lit satellites).
    public var magnitude: Double?
    /// 1-sigma positional uncertainty on the sky. For movers this is the cross-track component.
    public var positionalUncertainty: SkyAngle
    /// 1-sigma uncertainty along the direction of `angularVelocity` (e.g. SGP4 along-track error
    /// growing with element age, ADS-B report latency). nil = uncertainty is isotropic.
    public var alongTrackUncertainty: SkyAngle?
    public var expectedVisibility: ExpectedVisibility
    public var provenance: Provenance

    public init(id: SkyObjectID, kind: SkyObjectKind, displayName: String, position: Horizontal, epoch: Date,
                angularVelocity: AngularVelocity? = nil, rangeMeters: Double? = nil, magnitude: Double? = nil,
                positionalUncertainty: SkyAngle, alongTrackUncertainty: SkyAngle? = nil,
                expectedVisibility: ExpectedVisibility = .unknown, provenance: Provenance) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.position = position
        self.epoch = epoch
        self.angularVelocity = angularVelocity
        self.rangeMeters = rangeMeters
        self.magnitude = magnitude
        self.positionalUncertainty = positionalUncertainty
        self.alongTrackUncertainty = alongTrackUncertainty
        self.expectedVisibility = expectedVisibility
        self.provenance = provenance
    }
}

/// Anything that can list what is in the observer's sky at a time.
/// Implementations: star catalog, planet ephemeris, satellites, aircraft, sun/moon, community sightings.
///
/// Threading: called OFF the frame path, from the provider's own actor or task, typically on a
/// refresh timer (cadences in docs/ARCHITECTURE.md). May do I/O. Results are published to the frame
/// path as a `CandidateSnapshot` through a `LatestValue` box, never awaited by the frame path.
public protocol SkyCandidateProvider: Sendable {
    /// Short machine name, used in provenance and logs (e.g. "hipparcos", "celestrak-sgp4").
    var sourceName: String { get }
    /// Candidates for `observer` at `date`. May include objects below the horizon (the Navigator
    /// shows those as "below horizon"); consumers cull by altitude and view themselves.
    func candidates(for observer: Observer, at date: Date) async throws -> [SkyCandidate]
}
