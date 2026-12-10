import Foundation

/// Where the user is standing. WGS84 geodetic.
public struct Observer: Hashable, Sendable, Codable {
    public var latitude: SkyAngle
    /// East-positive.
    public var longitude: SkyAngle
    /// Above the WGS84 ellipsoid (not mean sea level). CoreLocation's `ellipsoidalAltitude`.
    public var heightMeters: Double
    /// 1-sigma horizontal position uncertainty, meters.
    public var horizontalAccuracyMeters: Double
    /// 1-sigma vertical position uncertainty, meters. nil when unknown. Used by triangulation (P4e).
    public var verticalAccuracyMeters: Double?

    public init(latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double, horizontalAccuracyMeters: Double,
                verticalAccuracyMeters: Double? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.heightMeters = heightMeters
        self.horizontalAccuracyMeters = horizontalAccuracyMeters
        self.verticalAccuracyMeters = verticalAccuracyMeters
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

/// Catalog astrometry for a star or deep-sky object: everything Ephemeris needs to compute its
/// apparent place at any date. Shared by Catalogs (which stores it) and Ephemeris (which transforms it),
/// so neither module imports the other.
public struct CatalogAstrometry: Hashable, Sendable, Codable {
    /// Position at `epochJulianYear`. Frame must be `.icrs`.
    public var position: Equatorial
    /// Epoch of `position`, Julian year in TT (Hipparcos 1991.25, Gaia DR3 2016.0).
    public var epochJulianYear: Double
    /// Proper motion in right ascension, multiplied by cos(dec), milliarcseconds per Julian year.
    public var properMotionRAcosDecMasPerYear: Double
    /// Proper motion in declination, milliarcseconds per Julian year.
    public var properMotionDecMasPerYear: Double
    /// Annual parallax, milliarcseconds. nil when unknown (treated as 0 = infinitely distant).
    public var parallaxMas: Double?
    /// Radial velocity, km/s, positive receding. nil when unknown.
    public var radialVelocityKmPerSecond: Double?

    public init(position: Equatorial, epochJulianYear: Double, properMotionRAcosDecMasPerYear: Double,
                properMotionDecMasPerYear: Double, parallaxMas: Double? = nil, radialVelocityKmPerSecond: Double? = nil) {
        self.position = position
        self.epochJulianYear = epochJulianYear
        self.properMotionRAcosDecMasPerYear = properMotionRAcosDecMasPerYear
        self.properMotionDecMasPerYear = properMotionDecMasPerYear
        self.parallaxMas = parallaxMas
        self.radialVelocityKmPerSecond = radialVelocityKmPerSecond
    }
}

/// A point in the camera image, normalized: (0, 0) is the top-left corner and (1, 1) the bottom-right
/// of the UPRIGHT image (interface orientation already applied), x to the right, y down.
/// Detections (Detection) and projections (Pointing) use this one space; SkyOverlay maps it to view
/// coordinates (aspect-fill crop). Values outside 0...1 are valid and mean "off the image".
public struct ImagePoint: Hashable, Sendable, Codable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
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

/// Unit quaternion (w, x, y, z), w first. Convention (Hamilton, active rotation, composition order)
/// is fixed by P1b in docs/COORDINATES.md section 5. Do not assume CoreMotion's or simd's conventions.
public struct Quaternion: Hashable, Sendable, Codable {
    public var w: Double, x: Double, y: Double, z: Double
    public init(w: Double, x: Double, y: Double, z: Double) { self.w = w; self.x = x; self.y = y; self.z = z }
    public static let identity = Quaternion(w: 1, x: 0, y: 0, z: 0)
}
