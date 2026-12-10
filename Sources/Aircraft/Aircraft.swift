import Foundation
import StarnapCore

// Owner prompt: P3c (ADS-B ingestion, dead-reckoning to "now", data age).

/// One aircraft state vector from an ADS-B aggregator.
public struct AircraftState: Hashable, Sendable, Codable {
    public var icao24: String
    public var callsign: String?
    public var latitude: SkyAngle
    public var longitude: SkyAngle
    public var geometricAltitudeMeters: Double?
    public var baroAltitudeMeters: Double?
    public var groundSpeedMetersPerSecond: Double?
    public var trackTrueNorth: SkyAngle?
    public var verticalRateMetersPerSecond: Double?
    /// Time of the last position report (not of the API response).
    public var positionTimestamp: Date

    public init(icao24: String, callsign: String?, latitude: SkyAngle, longitude: SkyAngle,
                geometricAltitudeMeters: Double?, baroAltitudeMeters: Double?,
                groundSpeedMetersPerSecond: Double?, trackTrueNorth: SkyAngle?,
                verticalRateMetersPerSecond: Double?, positionTimestamp: Date) {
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
    }
}

/// An ADS-B data source (OpenSky, adsb.lol, a local receiver...). See docs/DATA_SOURCES.md for terms.
public protocol AircraftSource: Sendable {
    var sourceName: String { get }
    func aircraft(around observer: Observer, radiusMeters: Double) async throws -> [AircraftState]
}
