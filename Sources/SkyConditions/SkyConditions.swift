import Foundation
import StarnapCore

// Owner prompt: P2b (sun/moon/twilight), P3d (weather/cloud context).
//
// Threading: computed off the frame path about once a minute (weather: every 15–30 min, via the
// backend or WeatherKit per P1c) and published through a `LatestValue<SkySnapshot>`.

public enum Twilight: String, Sendable, Codable {
    case day, civil, nautical, astronomical, night
}

/// Context that changes what is plausibly visible: daylight, moon glare, cloud cover.
public struct SkySnapshot: Hashable, Sendable, Codable {
    public var twilight: Twilight
    public var sun: Horizontal
    public var moon: Horizontal
    public var moonIlluminatedFraction: Double
    /// 0...1, nil when unknown.
    public var cloudCover: Double?
    /// Faintest magnitude we expect to be visible; drives label culling.
    public var limitingMagnitude: Double

    public init(twilight: Twilight, sun: Horizontal, moon: Horizontal, moonIlluminatedFraction: Double,
                cloudCover: Double?, limitingMagnitude: Double) {
        self.twilight = twilight
        self.sun = sun
        self.moon = moon
        self.moonIlluminatedFraction = moonIlluminatedFraction
        self.cloudCover = cloudCover
        self.limitingMagnitude = limitingMagnitude
    }
}

public protocol SkyConditionsProvider: Sendable {
    /// May do network I/O for weather; must still return a snapshot (with `cloudCover == nil`) offline.
    func snapshot(for observer: Observer, at date: Date) async throws -> SkySnapshot
}
