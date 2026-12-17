import Foundation
import StarnapCore

/// Atmospheric refraction (docs/COORDINATES.md §9): Bennett (1982) with the pressure/temperature
/// factor, exactly as Skyfield implements it for h ≥ −1°, a smooth taper to zero between −1° and
/// −5° (so the apparent altitude is continuous and increasing everywhere), none below −5°.
public enum Refraction {
    /// Density scale height used for targets inside the atmosphere, meters.
    public static let densityScaleHeightMeters = 8_434.0
    /// Below this geometric altitude (degrees) the Bennett model is tapered (Skyfield stops here).
    static let taperStartDegrees = -1.0
    /// At and below this geometric altitude (degrees) no refraction is applied.
    static let taperEndDegrees = -5.0

    /// Apparent (refracted) altitude of an object at geometric altitude `altitude`.
    public static func apparentAltitude(fromGeometric altitude: SkyAngle, atmosphere: Atmosphere) -> SkyAngle {
        let degrees = apparentDegrees(geometric: altitude.degrees, factor: factor(atmosphere)).altitude
        return SkyAngle(degrees: degrees)
    }

    /// Geometric altitude of an object seen at apparent altitude `altitude`; inverse of
    /// `apparentAltitude(fromGeometric:atmosphere:)` to 1e−9°.
    public static func geometricAltitude(fromApparent altitude: SkyAngle, atmosphere: Atmosphere) -> SkyAngle {
        SkyAngle(degrees: geometricDegrees(apparent: altitude.degrees, factor: factor(atmosphere)))
    }

    /// Bennett's refraction R for an apparent altitude, no taper (≥ 0; zero above 89.92°).
    public static func bennett(apparentAltitude: SkyAngle, atmosphere: Atmosphere) -> SkyAngle {
        SkyAngle(degrees: bennettDegrees(apparentAltitude.degrees, factor: factor(atmosphere)).refraction)
    }

    /// Fraction of the astronomical refraction that displaces a target `heightAboveObserverMeters`
    /// above the observer (flat-atmosphere chord through an exponential atmosphere):
    /// g = 1 − (H/Δh)(1 − e^(−Δh/H)); 0 at or below the observer, → 1 far above the atmosphere.
    public static func finiteHeightFactor(heightAboveObserverMeters: Double) -> Double {
        guard heightAboveObserverMeters > 0 else { return 0 }
        let x = heightAboveObserverMeters / densityScaleHeightMeters
        return 1 + expm1(-x) / x
    }
}

extension Refraction {
    /// 0.28 P / (T + 273), Skyfield's pressure and temperature factor; 0 for vacuum or nonsense input.
    static func factor(_ atmosphere: Atmosphere) -> Double {
        let kelvin = atmosphere.temperatureCelsius + 273
        guard atmosphere.pressureHectopascals > 0, kelvin > 0 else { return 0 }
        return 0.28 * atmosphere.pressureHectopascals / kelvin
    }

    /// Bennett's R(h_a) in degrees and its slope dR/dh_a, for apparent altitude `ha` in degrees.
    static func bennettDegrees(_ ha: Double, factor k: Double) -> (refraction: Double, slope: Double) {
        let shift = 7.31 / (ha + 4.4)
        let t = tan((ha + shift) * AstroConstants.degreesToRadians)
        let r = 0.016667 / t * k
        guard r > 0, t.isFinite else { return (0, 0) }
        // d/dθ cot θ = −(1 + cot²θ); dθ/dh = 1 − 7.31/(h + 4.4)², angles in degrees.
        let slope = -r * (t + 1 / t) * AstroConstants.degreesToRadians * (1 - shift / (ha + 4.4))
        return (r, slope)
    }

    /// Apparent altitude (degrees) for geometric altitude `h`, and dh_apparent/dh.
    static func apparentDegrees(geometric h: Double, factor k: Double) -> (altitude: Double, slope: Double) {
        guard k > 0, h > taperEndDegrees else { return (h, 1) }
        if h >= taperStartDegrees {
            // Newton on g(a) = a − h − R(a) from a = h: 2.3 evaluations on average, at most 4.
            // Convergence is quadratic, so after a step below 1e−7° the error is below 1e−13°;
            // the slope of that last evaluation serves as dR/da at the root.
            var a = h
            var slope = 0.0
            for _ in 0..<12 {
                let (r, rSlope) = bennettDegrees(a, factor: k)
                slope = rSlope
                let step = (a - h - r) / (1 - rSlope)
                a -= step
                if abs(step) < 1e-7 { break }
            }
            return (a, 1 / (1 - slope))
        }
        let edge = apparentDegrees(geometric: taperStartDegrees, factor: k).altitude - taperStartDegrees
        let x = (h - taperEndDegrees) / (taperStartDegrees - taperEndDegrees)
        let smooth = x * x * (3 - 2 * x)
        let smoothSlope = 6 * x * (1 - x) / (taperStartDegrees - taperEndDegrees)
        return (h + edge * smooth, 1 + edge * smoothSlope)
    }

    /// Geometric altitude (degrees) for apparent altitude `a` (inverse of `apparentDegrees`).
    static func geometricDegrees(apparent a: Double, factor k: Double) -> Double {
        guard k > 0, a > taperEndDegrees else { return a }
        let startApparent = apparentDegrees(geometric: taperStartDegrees, factor: k).altitude
        if a >= startApparent {
            return a - bennettDegrees(a, factor: k).refraction
        }
        // Taper: h + edge·s(x) is smooth with slope in [1, 1.4]; Newton converges in a few steps.
        var h = min(max(a, taperEndDegrees), taperStartDegrees)
        for _ in 0..<20 {
            let (value, slope) = apparentDegrees(geometric: h, factor: k)
            let step = (value - a) / slope
            h = min(max(h - step, taperEndDegrees), taperStartDegrees)
            if abs(step) < 1e-12 { break }
        }
        return h
    }

    /// Refraction of a target inside or above the atmosphere: the astronomical value scaled by
    /// `scale` (1 above the atmosphere, `finiteHeightFactor` for aircraft). Degrees.
    static func apparentDegrees(geometric h: Double, factor k: Double, scale: Double) -> (altitude: Double, slope: Double) {
        let full = apparentDegrees(geometric: h, factor: k)
        return (h + scale * (full.altitude - h), 1 + scale * (full.slope - 1))
    }
}

extension Atmosphere {
    /// International Standard Atmosphere at a height (troposphere, clamped to −500…11,000 m):
    /// T = 15 − 0.0065·h °C, P = 1013.25·(1 − 2.25577e−5·h)^5.25588 hPa. Use it when neither the
    /// barometer nor weather data are available.
    public static func internationalStandard(heightMeters: Double) -> Atmosphere {
        let h = min(max(heightMeters, -500), 11_000)
        return Atmosphere(temperatureCelsius: 15 - 0.0065 * h,
                          pressureHectopascals: 1013.25 * pow(1 - 2.25577e-5 * h, 5.25588))
    }
}
