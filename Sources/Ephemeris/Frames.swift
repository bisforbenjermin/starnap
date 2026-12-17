import Foundation
import StarnapCore

/// Where a target is in the observer's sky and how it moves there, at one instant
/// (docs/COORDINATES.md §10). Feeds `SkyCandidate.position`, `angularVelocity` and `rangeMeters`.
public struct TopocentricState: Hashable, Sendable {
    public var horizontal: Horizontal
    /// Tangent-plane angular velocity at `horizontal` (refracted rates when `horizontal.refracted`).
    public var angularVelocity: AngularVelocity
    /// Distance from the observer, meters; nil for stars.
    public var rangeMeters: Double?
    /// d(range)/dt, m/s (positive receding); nil for stars.
    public var rangeRateMetersPerSecond: Double?

    public init(horizontal: Horizontal, angularVelocity: AngularVelocity, rangeMeters: Double?,
                rangeRateMetersPerSecond: Double?) {
        self.horizontal = horizontal
        self.angularVelocity = angularVelocity
        self.rangeMeters = rangeMeters
        self.rangeRateMetersPerSecond = rangeRateMetersPerSecond
    }
}

/// The observer's local frame on the rotating Earth: WGS84 position and the ITRS → ENU rotation.
/// Time-independent, so Earth-fixed targets such as aircraft need only this (§8).
public struct ObserverFrame: Hashable, Sendable {
    public let observer: Observer
    /// Observer position in ITRS, meters.
    public let positionITRS: Vector3
    /// Rows: East, North, Up in ITRS axes.
    let itrsToENU: Matrix3
    /// Earth's rotation vector in ENU axes, rad/s: ω_E · (0, cos φ, sin φ).
    let rotationENU: Vector3

    public init(observer: Observer) {
        self.observer = observer
        positionITRS = WGS84.itrs(latitude: observer.latitude, longitude: observer.longitude,
                                  heightMeters: observer.heightMeters)
        itrsToENU = WGS84.itrsToENU(latitude: observer.latitude, longitude: observer.longitude)
        rotationENU = Vector3(0, cos(observer.latitude.radians), sin(observer.latitude.radians))
            * AstroConstants.earthRotationRate
    }

    /// ENU components of a vector given in ITRS axes (a direction, offset or velocity).
    public func enu(fromITRS vector: Vector3) -> Vector3 { itrsToENU * vector }

    /// Direction and range of a WGS84 point (e.g. an aircraft; height above the ellipsoid).
    public func horizontal(fromGeodeticLatitude latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double,
                           atmosphere: Atmosphere?) -> (horizontal: Horizontal, rangeMeters: Double) {
        let s = state(fromGeodeticLatitude: latitude, longitude: longitude, heightMeters: heightMeters,
                      velocityENUMetersPerSecond: Vector3(0, 0, 0), atmosphere: atmosphere)
        return (s.horizontal, s.rangeMeters ?? 0)
    }

    /// Direction, range and motion of a WGS84 point moving with `velocity` given in the target's own
    /// local East-North-Up axes (ADS-B ground speed, track and vertical rate), m/s.
    public func state(fromGeodeticLatitude latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double,
                      velocityENUMetersPerSecond velocity: Vector3, atmosphere: Atmosphere?) -> TopocentricState {
        let target = WGS84.itrs(latitude: latitude, longitude: longitude, heightMeters: heightMeters)
        let targetVelocityITRS = WGS84.itrsToENU(latitude: latitude, longitude: longitude).transposedTimes(velocity)
        let position = itrsToENU * (target - positionITRS)
        let scale = Refraction.finiteHeightFactor(heightAboveObserverMeters: position.z)
        return Motion.state(positionENU: position, velocityENU: itrsToENU * targetVelocityITRS,
                            atmosphere: atmosphere, refractionScale: scale, hasRange: true)
    }
}

/// Everything about one observer at one instant that targets share: Earth orientation, the
/// GCRS → ENU rotation, the observer's geocentric and barycentric state. Build one per instant and
/// evaluate many stars, satellites or bodies against it (docs/COORDINATES.md §10).
public struct TopocentricFrame: Sendable {
    public let time: AstroTime
    public let earthOrientation: EarthOrientation
    public let local: ObserverFrame
    public var observer: Observer { local.observer }

    /// GCRS → ENU: E(φ, λ) · R3(GAST) · N · P · B.
    let gcrsToENU: Matrix3
    /// Observer relative to the geocentre in GCRS axes: km and km/s.
    let observerGCRSKm: Vector3
    let observerGCRSVelocityKmPerSecond: Vector3
    /// Stars only (§4): observer barycentric position (AU, Keplerian Earth) and aberration β = v/c.
    let starObserverAU: Vector3
    let starBeta: Vector3
    let starInverseGamma: Double
    /// TEME → ITRS rotation R3(θ₈₂) as cosine and sine.
    let temeCos: Double
    let temeSin: Double

    public init(observer: Observer, time: AstroTime) {
        let orientation = EarthOrientation(time: time)
        let local = ObserverFrame(observer: observer)
        self.time = time
        self.earthOrientation = orientation
        self.local = local
        gcrsToENU = local.itrsToENU * orientation.celestialToTerrestrial
        let positionKm = local.positionITRS * 0.001
        let velocityITRS = Vector3(0, 0, AstroConstants.earthRotationRate).cross(positionKm)
        observerGCRSKm = orientation.celestialToTerrestrial.transposedTimes(positionKm)
        observerGCRSVelocityKmPerSecond = orientation.celestialToTerrestrial.transposedTimes(velocityITRS)
        let earth = KeplerEarth.state(julianDateTT: time.jdTT)
        starObserverAU = earth.positionAU + observerGCRSKm * (1 / AstroConstants.astronomicalUnitKm)
        let beta = (earth.velocityKmPerSecond + observerGCRSVelocityKmPerSecond)
            * (1 / AstroConstants.speedOfLightKmPerSecond)
        starBeta = beta
        starInverseGamma = (1 - beta.dot(beta)).squareRoot()
        temeCos = cos(orientation.gmst1982.radians)
        temeSin = sin(orientation.gmst1982.radians)
    }
}

// MARK: - Satellites (§7)

extension TopocentricFrame {
    /// ITRS position (or velocity, without the rotation term) of a TEME vector: R3(θ₈₂) · v.
    func itrs(fromTEME v: Vector3) -> Vector3 {
        Vector3(temeCos * v.x + temeSin * v.y, -temeSin * v.x + temeCos * v.y, v.z)
    }

    /// Direction and range of an SGP4 TEME position (meters). Geometric, like Skyfield.
    public func horizontal(fromTEMEPositionMeters position: Vector3,
                           atmosphere: Atmosphere?) -> (horizontal: Horizontal, rangeMeters: Double) {
        let enu = local.itrsToENU * (itrs(fromTEME: position) - local.positionITRS)
        let s = Motion.state(positionENU: enu, velocityENU: Vector3(0, 0, 0), atmosphere: atmosphere,
                             refractionScale: 1, hasRange: true)
        return (s.horizontal, s.rangeMeters ?? 0)
    }

    /// Direction, range and motion of an SGP4 TEME state (meters, m/s).
    public func state(fromTEMEPositionMeters position: Vector3, velocityMetersPerSecond velocity: Vector3,
                      atmosphere: Atmosphere?) -> TopocentricState {
        let r = itrs(fromTEME: position)
        let v = itrs(fromTEME: velocity) - Vector3(0, 0, AstroConstants.gmst1982Rate).cross(r)
        return Motion.state(positionENU: local.itrsToENU * (r - local.positionITRS), velocityENU: local.itrsToENU * v,
                            atmosphere: atmosphere, refractionScale: 1, hasRange: true)
    }
}

// MARK: - Shared geometry

/// Turns a topocentric ENU position and velocity into a `TopocentricState` (§10).
enum Motion {
    static func state(positionENU r: Vector3, velocityENU v: Vector3, atmosphere: Atmosphere?,
                      refractionScale: Double, hasRange: Bool) -> TopocentricState {
        let range = r.length
        let u = r * (1 / range)
        let horizontalLength = (u.x * u.x + u.y * u.y).squareRoot()
        let sinAz = horizontalLength > 0 ? u.x / horizontalLength : 0
        let cosAz = horizontalLength > 0 ? u.y / horizontalLength : 1
        let uDot = (v - u * v.dot(u)) * (1 / range)
        var azimuthal = uDot.x * cosAz - uDot.y * sinAz
        var altitudeRate = -(uDot.x * sinAz + uDot.y * cosAz) * u.z + uDot.z * horizontalLength
        var horizontal = Horizontal(enu: u, refracted: false)
        if let atmosphere {
            let geometric = horizontal.altitude.degrees
            let refracted = Refraction.apparentDegrees(geometric: geometric, factor: Refraction.factor(atmosphere),
                                                       scale: refractionScale)
            horizontal = Horizontal(azimuth: horizontal.azimuth, altitude: SkyAngle(degrees: refracted.altitude),
                                    refracted: true)
            altitudeRate *= refracted.slope
            if horizontalLength > 1e-12 {
                azimuthal *= cos(horizontal.altitude.radians) / horizontalLength
            }
        }
        return TopocentricState(horizontal: horizontal,
                                angularVelocity: AngularVelocity(azimuthalRadiansPerSecond: azimuthal,
                                                                 altitudeRadiansPerSecond: altitudeRate),
                                rangeMeters: hasRange ? range : nil,
                                rangeRateMetersPerSecond: hasRange ? v.dot(u) : nil)
    }

    /// Relativistic aberration of the unit vector `u` for an observer moving with β = v/c
    /// (`inverseGamma` = √(1 − β²)): the result is shifted toward β and normalized.
    static func aberrate(_ u: Vector3, beta: Vector3, inverseGamma: Double) -> Vector3 {
        let p = u.dot(beta)
        let w = u * inverseGamma + beta * (1 + p / (1 + inverseGamma))
        return w * (1 / w.length)
    }
}
