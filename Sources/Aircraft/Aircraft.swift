import Foundation
import StarnapCore

// Owner prompt: P3c (ADS-B ingestion, dead-reckoning to "now", data age).
//
// Threading: the aircraft provider polls the Starnap backend's regional proxy (never an ADS-B
// aggregator directly) every few seconds from its own actor, dead-reckons to the snapshot epoch and
// publishes candidates with `angularVelocity`, so the frame path can extrapolate between polls.

/// One aircraft state vector as relayed by the backend proxy. Id is `icao:<icao24>`.
public struct AircraftState: Hashable, Sendable, Codable {
    /// 6 lowercase hex digits, optionally prefixed with `~` for non-ICAO addresses (see `SkyObjectID`).
    public var icao24: String
    public var callsign: String?
    public var latitude: SkyAngle
    /// East-positive.
    public var longitude: SkyAngle
    /// GNSS height above the WGS84 ellipsoid, meters, when the aircraft reports it.
    public var geometricAltitudeMeters: Double?
    /// Pressure altitude (standard atmosphere, 1013.25 hPa), meters. Not a geometric height.
    public var baroAltitudeMeters: Double?
    public var groundSpeedMetersPerSecond: Double?
    /// Track over ground, from TRUE north, clockwise.
    public var trackTrueNorth: SkyAngle?
    public var verticalRateMetersPerSecond: Double?
    /// Time of the last position report (not of the API response).
    public var positionTimestamp: Date
    /// Upstream feed and its license id as tagged by the backend, e.g. "opensky" / "LicenseRef-OpenSky".
    /// Copied into `Provenance.source` and `Provenance.license`.
    public var source: String
    public var license: String?

    public init(icao24: String, callsign: String?, latitude: SkyAngle, longitude: SkyAngle,
                geometricAltitudeMeters: Double?, baroAltitudeMeters: Double?,
                groundSpeedMetersPerSecond: Double?, trackTrueNorth: SkyAngle?,
                verticalRateMetersPerSecond: Double?, positionTimestamp: Date,
                source: String, license: String?) {
        self.icao24 = icao24
        self.callsign = callsign
        self.latitude = latitude
        self.longitude = longitude
        self.geometricAltitudeMeters = geometricAltitudeMeters
        self.baroAltitudeMeters = baroAltitudeMeters
        self.groundSpeedMetersPerSecond = groundSpeedMetersPerSecond
        self.trackTrueNorth = trackTrueNorth
        self.verticalRateMetersPerSecond = verticalRateMetersPerSecond
        self.positionTimestamp = positionTimestamp
        self.source = source
        self.license = license
    }
}

/// An ADS-B data source: in the app, the Starnap backend's regional proxy (docs/DATA_SOURCES.md).
/// Async network I/O; never called on the frame path.
public protocol AircraftSource: Sendable {
    var sourceName: String { get }
    /// Aircraft within `radiusMeters` (ground distance) of the observer.
    func aircraft(around observer: Observer, radiusMeters: Double) async throws -> [AircraftState]
}
