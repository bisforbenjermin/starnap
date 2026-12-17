import Foundation
import StarnapCore

/// The WGS84 ellipsoid: geodetic ↔ ITRS (Earth-centred, Earth-fixed) conversion in meters
/// (docs/COORDINATES.md §8). Heights are above the ellipsoid, latitudes geodetic.
public enum WGS84 {
    public static let semiMajorAxisMeters = 6_378_137.0
    public static let flattening = 1 / 298.257_223_563
    public static let eccentricitySquared = flattening * (2 - flattening)

    /// ITRS position (meters) of a geodetic point.
    public static func itrs(latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double) -> Vector3 {
        let sinLat = sin(latitude.radians), cosLat = cos(latitude.radians)
        let n = semiMajorAxisMeters / (1 - eccentricitySquared * sinLat * sinLat).squareRoot()
        return Vector3((n + heightMeters) * cosLat * cos(longitude.radians),
                       (n + heightMeters) * cosLat * sin(longitude.radians),
                       (n * (1 - eccentricitySquared) + heightMeters) * sinLat)
    }

    /// Geodetic coordinates of an ITRS point (meters). Iterates φ = atan2(z + e²N sin φ, p), which
    /// converges by a factor ≤ e² per step; exact to < 0.1 mm from the geocentre's vicinity to the Moon.
    public static func geodetic(fromITRS r: Vector3) -> (latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double) {
        let p = (r.x * r.x + r.y * r.y).squareRoot()
        var latitude = atan2(r.z, p * (1 - eccentricitySquared))
        for _ in 0..<10 {
            let sinLat = sin(latitude)
            let n = semiMajorAxisMeters / (1 - eccentricitySquared * sinLat * sinLat).squareRoot()
            let next = atan2(r.z + eccentricitySquared * n * sinLat, p)
            let converged = abs(next - latitude) < 1e-15
            latitude = next
            if converged { break }
        }
        let sinLat = sin(latitude)
        let height = p * cos(latitude) + r.z * sinLat
            - semiMajorAxisMeters * (1 - eccentricitySquared * sinLat * sinLat).squareRoot()
        return (SkyAngle(radians: latitude), SkyAngle(radians: atan2(r.y, r.x)), height)
    }

    /// Rows: the East, North and Up unit vectors at (latitude, longitude), in ITRS axes.
    static func itrsToENU(latitude: SkyAngle, longitude: SkyAngle) -> Matrix3 {
        let sinLat = sin(latitude.radians), cosLat = cos(latitude.radians)
        let sinLon = sin(longitude.radians), cosLon = cos(longitude.radians)
        return Matrix3(-sinLon, cosLon, 0,
                       -sinLat * cosLon, -sinLat * sinLon, cosLat,
                       cosLat * cosLon, cosLat * sinLon, sinLat)
    }
}
