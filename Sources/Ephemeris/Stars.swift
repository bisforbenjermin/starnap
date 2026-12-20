import Foundation
import StarnapCore

// Catalog astrometry → topocentric apparent place (docs/COORDINATES.md §4).

extension TopocentricFrame {
    /// Apparent direction of a catalog object (no refraction).
    public func horizontal(of object: CatalogAstrometry, atmosphere: Atmosphere?) -> Horizontal {
        state(of: object, atmosphere: atmosphere).horizontal
    }

    /// Apparent direction and diurnal motion of a catalog object (`rangeMeters` is nil).
    public func state(of object: CatalogAstrometry, atmosphere: Atmosphere?) -> TopocentricState {
        let u = apparentENU(of: object)
        return Motion.state(positionENU: u, velocityENU: local.rotationENU.cross(u) * -1, atmosphere: atmosphere,
                            refractionScale: 1, hasRange: false)
    }

    /// Batch form for the star provider: one scalar loop, no per-star allocation
    /// (budget: 5,000 stars < 5 ms p95 on CI, docs/COORDINATES.md §14).
    public func horizontal(of objects: [CatalogAstrometry], atmosphere: Atmosphere?) -> [Horizontal] {
        let k = atmosphere.map(Refraction.factor) ?? 0
        let refracted = atmosphere != nil
        let toRadians = AstroConstants.degreesToRadians, twoPi = 2 * Double.pi
        let refractionFloor = Refraction.taperEndDegrees * toRadians
        // Raw pointers in and out: debug builds (what CI times) do not specialize Array's generic
        // iteration and append, which cost more than the astrometry itself.
        return objects.withUnsafeBufferPointer { stars in
            [Horizontal](unsafeUninitializedCapacity: stars.count) { output, initialized in
                guard let input = stars.baseAddress, let out = output.baseAddress else { return }
                var index = 0
                while index < stars.count {
                    let u = apparentENU(of: input[index])
                    var azimuth = atan2(u.x, u.y)
                    if azimuth < 0 { azimuth += twoPi }
                    if azimuth >= twoPi { azimuth = 0 }
                    var altitude = atan2(u.z, (u.x * u.x + u.y * u.y).squareRoot())
                    if refracted, altitude > refractionFloor {
                        altitude = Refraction.apparentDegrees(geometric: altitude / toRadians, factor: k).altitude * toRadians
                    }
                    (out + index).initialize(to: Horizontal(azimuth: SkyAngle(radians: azimuth),
                                                            altitude: SkyAngle(radians: altitude), refracted: refracted))
                    index += 1
                }
                initialized = stars.count
            }
        }
    }

    /// Unit vector of the apparent direction in ENU: space motion, parallax, aberration, rotation.
    /// Written with scalars because it is the hot loop of the star provider.
    func apparentENU(of object: CatalogAstrometry) -> Vector3 {
        let ra = object.position.rightAscension.radians, dec = object.position.declination.radians
        let sinRA = sin(ra), cosRA = cos(ra), sinDec = sin(dec), cosDec = cos(dec)
        let ux = cosDec * cosRA, uy = cosDec * sinRA, uz = sinDec
        let days = time.jdTT - (AstroConstants.j2000 + (object.epochJulianYear - 2000) * AstroConstants.daysPerJulianYear)
        let radialVelocity = object.radialVelocityKmPerSecond ?? 0
        let doppler = 1 / (1 - radialVelocity / AstroConstants.speedOfLightKmPerSecond)
        let pmRA = object.properMotionRAcosDecMasPerYear, pmDec = object.properMotionDecMasPerYear
        let px: Double, py: Double, pz: Double
        if let parallax = object.parallaxMas, parallax > 0 {
            // Positions in AU, velocities in AU/day (Skyfield/NOVAS space motion). Distance 1/sin p,
            // with sin p = p to 4e−12 (relative) for any star (p < 1″).
            let distance = 1 / (parallax * AstroConstants.masToRadians)
            let perMas = doppler / (parallax * AstroConstants.daysPerJulianYear) * days
            let radial = radialVelocity * AstroConstants.secondsPerDay / AstroConstants.astronomicalUnitKm * doppler * days
            let dRA = pmRA * perMas, dDec = pmDec * perMas
            px = (distance + radial) * ux - dRA * sinRA - dDec * sinDec * cosRA - starObserverAU.x
            py = (distance + radial) * uy + dRA * cosRA - dDec * sinDec * sinRA - starObserverAU.y
            pz = (distance + radial) * uz + dDec * cosDec - starObserverAU.z
        } else {
            let scale = doppler * AstroConstants.masToRadians / AstroConstants.daysPerJulianYear * days
            let dRA = pmRA * scale, dDec = pmDec * scale
            px = ux - dRA * sinRA - dDec * sinDec * cosRA
            py = uy + dRA * cosRA - dDec * sinDec * sinRA
            pz = uz + dDec * cosDec
        }
        // Aberration (Motion.aberrate) and the GCRS → ENU rotation, written out for the hot loop.
        let inverseLength = 1 / (px * px + py * py + pz * pz).squareRoot()
        let ux1 = px * inverseLength, uy1 = py * inverseLength, uz1 = pz * inverseLength
        let bx = starBeta.x, by = starBeta.y, bz = starBeta.z, g = starInverseGamma
        let f = 1 + (ux1 * bx + uy1 * by + uz1 * bz) / (1 + g)
        let wx = ux1 * g + bx * f, wy = uy1 * g + by * f, wz = uz1 * g + bz * f
        let m = gcrsToENU
        let ex = m.m00 * wx + m.m01 * wy + m.m02 * wz
        let ey = m.m10 * wx + m.m11 * wy + m.m12 * wz
        let ez = m.m20 * wx + m.m21 * wy + m.m22 * wz
        let inverseNorm = 1 / (ex * ex + ey * ey + ez * ez).squareRoot()
        return Vector3(ex * inverseNorm, ey * inverseNorm, ez * inverseNorm)
    }
}

/// Heliocentric Earth–Moon barycenter from Standish's Keplerian elements (JPL "Approximate positions
/// of the planets", table 1, 1800–2050), in ICRS axes. Used only for stellar aberration (≤ 0.02″) and
/// parallax (≤ 0.007″), so the star path needs no ephemeris file.
enum KeplerEarth {
    static func state(julianDateTT jd: Double) -> (positionAU: Vector3, velocityKmPerSecond: Vector3) {
        let deg = AstroConstants.degreesToRadians
        let t = (jd - AstroConstants.j2000) / AstroConstants.daysPerJulianCentury
        let a = 1.00000261 + 0.00000562 * t
        let e = 0.01671123 - 0.00004392 * t
        let inclination = (-0.00001531 - 0.01294668 * t) * deg
        let meanLongitude = (100.46457166 + 35_999.37244981 * t) * deg
        let perihelion = (102.93768193 + 0.32327364 * t) * deg
        let meanAnomaly = (meanLongitude - perihelion).truncatingRemainder(dividingBy: 2 * Double.pi)
        var anomaly = meanAnomaly
        for _ in 0..<8 {
            anomaly -= (anomaly - e * sin(anomaly) - meanAnomaly) / (1 - e * cos(anomaly))
        }
        let meanMotion = 35_999.37244981 * deg / (AstroConstants.daysPerJulianCentury * AstroConstants.secondsPerDay)
        let root = (1 - e * e).squareRoot()
        let anomalyRate = meanMotion / (1 - e * cos(anomaly))
        let orbit = Vector3(a * (cos(anomaly) - e), a * root * sin(anomaly), 0)
        let orbitVelocity = Vector3(-a * sin(anomaly) * anomalyRate, a * root * cos(anomaly) * anomalyRate, 0)
        // Orbit plane → J2000 ecliptic (node Ω = 0, argument of perihelion ϖ) → equator (ε₀ = 84381.406″).
        let toEquator = Matrix3.r1(-84_381.406 * AstroConstants.arcsecondsToRadians) * Matrix3.r1(-inclination)
            * Matrix3.r3(-perihelion)
        return (toEquator * orbit, toEquator * orbitVelocity * AstroConstants.astronomicalUnitKm)
    }
}
