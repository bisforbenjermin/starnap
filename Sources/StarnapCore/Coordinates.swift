import Foundation

/// Where the user is standing. WGS84 geodetic.
public struct Observer: Hashable, Sendable, Codable {
    public var latitude: SkyAngle
    public var longitude: SkyAngle          // east-positive
    public var heightMeters: Double      // above the WGS84 ellipsoid (not mean sea level)
    /// 1-sigma horizontal position uncertainty, meters.
    public var horizontalAccuracyMeters: Double

    public init(latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double, horizontalAccuracyMeters: Double) {
        self.latitude = latitude
        self.longitude = longitude
        self.heightMeters = heightMeters
        self.horizontalAccuracyMeters = horizontalAccuracyMeters
    }
}

/// Topocentric horizontal coordinates: what the user actually sees.
/// Azimuth is measured from TRUE north, clockwise (east = 90°). Altitude is above the horizon.
public struct Horizontal: Hashable, Sendable, Codable {
    public var azimuth: SkyAngle
    public var altitude: SkyAngle
    /// Whether atmospheric refraction has been applied (apparent) or not (geometric).
    public var refracted: Bool

    public init(azimuth: SkyAngle, altitude: SkyAngle, refracted: Bool) {
        self.azimuth = azimuth
        self.altitude = altitude
        self.refracted = refracted
    }
}

/// Celestial reference frames used in the pipeline. Prompt 1b defines every transform between them.
public enum CelestialFrame: String, Sendable, Codable {
    case icrs            // catalogs (Hipparcos/Gaia), J2000-ish inertial
    case gcrs            // geocentric, aberration applied
    case cirs            // celestial intermediate
    case teme            // SGP4 output frame
    case itrs            // Earth-fixed (ECEF)
    case enu             // local east-north-up at the observer
}

/// Right ascension / declination in a given frame.
public struct Equatorial: Hashable, Sendable, Codable {
    public var rightAscension: SkyAngle
    public var declination: SkyAngle
    public var frame: CelestialFrame

    public init(rightAscension: SkyAngle, declination: SkyAngle, frame: CelestialFrame) {
        self.rightAscension = rightAscension
        self.declination = declination
        self.frame = frame
    }
}

/// Plain 3-vector, used for Cartesian positions/velocities. Units documented at each use site.
public struct Vector3: Hashable, Sendable, Codable {
    public var x: Double, y: Double, z: Double
    public init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
    public var length: Double { (x * x + y * y + z * z).squareRoot() }
    public static func - (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func + (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func * (a: Vector3, s: Double) -> Vector3 { Vector3(a.x * s, a.y * s, a.z * s) }
    public func dot(_ b: Vector3) -> Double { x * b.x + y * b.y + z * b.z }
    public func cross(_ b: Vector3) -> Vector3 {
        Vector3(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x)
    }
}

/// Unit quaternion (w, x, y, z). Convention (Hamilton, active rotation) is fixed by P1b/P2a in docs/COORDINATES.md.
public struct Quaternion: Hashable, Sendable, Codable {
    public var w: Double, x: Double, y: Double, z: Double
    public init(w: Double, x: Double, y: Double, z: Double) { self.w = w; self.x = x; self.y = y; self.z = z }
    public static let identity = Quaternion(w: 1, x: 0, y: 0, z: 0)
}
