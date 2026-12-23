import Foundation
import StarnapCore

/// Orientation of the Earth at one instant (docs/COORDINATES.md §3): IAU 2006 precession with the
/// IERS frame bias, IAU 2000B nutation truncated to its 20 largest terms, the Earth rotation angle,
/// GMST (IAU 2006), GAST (equinox based) and GMST 1982 for SGP4's TEME frame. Polar motion is
/// ignored (≤ 0.6″), so "terrestrial" means ITRS ≈ TIRS ≈ PEF.
public struct EarthOrientation: Hashable, Sendable {
    /// Earth rotation angle (from UT1).
    public let earthRotationAngle: SkyAngle
    /// Greenwich mean sidereal time, IAU 2006 (from UT1 and TT).
    public let greenwichMeanSiderealTime: SkyAngle
    /// Greenwich apparent sidereal time: GMST + Δψ cos ε_A.
    public let greenwichApparentSiderealTime: SkyAngle
    /// GMST by the IAU 1982 formula at UT1: the rotation from TEME to the pseudo Earth-fixed frame.
    public let gmst1982: SkyAngle
    /// Mean obliquity of the ecliptic of date, IAU 2006.
    public let meanObliquity: SkyAngle
    /// Nutation in longitude Δψ (20-term IAU 2000B).
    public let nutationInLongitude: SkyAngle
    /// Nutation in obliquity Δε (20-term IAU 2000B).
    public let nutationInObliquity: SkyAngle

    /// GCRS → mean equator and equinox of date: P · B.
    let biasPrecession: Matrix3
    /// GCRS → true equator and equinox of date: N · P · B.
    let biasPrecessionNutation: Matrix3
    /// GCRS → ITRS: R3(GAST) · N · P · B.
    let celestialToTerrestrial: Matrix3

    public init(time: AstroTime) {
        let t = (time.jdTT - AstroConstants.j2000) / AstroConstants.daysPerJulianCentury
        let epsilon = Self.meanObliquity(t)
        let (dpsi, deps) = Self.nutation(t)
        let bp = Self.precession(t) * Self.frameBias
        let npb = Self.nutationMatrix(meanObliquity: epsilon, dpsi: dpsi, deps: deps) * bp
        let era = Self.earthRotationAngle(jdUT1: time.jdUT1)
        let gmst = (era + Self.gmstPolynomial(t)).wrappedToTwoPi
        let gast = (gmst + dpsi * cos(epsilon)).wrappedToTwoPi

        earthRotationAngle = SkyAngle(radians: era)
        greenwichMeanSiderealTime = SkyAngle(radians: gmst)
        greenwichApparentSiderealTime = SkyAngle(radians: gast)
        gmst1982 = SkyAngle(radians: Self.gmst1982(jdUT1: time.jdUT1))
        meanObliquity = SkyAngle(radians: epsilon)
        nutationInLongitude = SkyAngle(radians: dpsi)
        nutationInObliquity = SkyAngle(radians: deps)
        biasPrecession = bp
        biasPrecessionNutation = npb
        celestialToTerrestrial = Matrix3.r3(gast) * npb
    }
}

extension EarthOrientation {
    private static let arcsec = AstroConstants.arcsecondsToRadians

    /// IERS 2003 frame bias: ξ₀ = −16.6170 mas, η₀ = −6.8192 mas, dα₀ = −14.6 mas.
    static let frameBias: Matrix3 = Matrix3.r1(0.0068192 * arcsec) * Matrix3.r2(-0.0166170 * arcsec)
        * Matrix3.r3(-0.0146 * arcsec)

    /// IAU 2006 precession, P = R3(−z_A) · R2(θ_A) · R3(−ζ_A); `t` in Julian centuries of TT from J2000.
    static func precession(_ t: Double) -> Matrix3 {
        let zeta = horner(t, [2.650545, 2306.083227, 0.2988499, 0.01801828, -0.000005971, -0.0000003173]) * arcsec
        let z = horner(t, [-2.650545, 2306.077181, 1.0927348, 0.01826837, -0.000028596, -0.0000002904]) * arcsec
        let theta = horner(t, [0, 2004.191903, -0.4294934, -0.04182264, -0.000007089, -0.0000001274]) * arcsec
        return Matrix3.r3(-z) * Matrix3.r2(theta) * Matrix3.r3(-zeta)
    }

    /// Mean obliquity of the ecliptic, IAU 2006, radians.
    static func meanObliquity(_ t: Double) -> Double {
        horner(t, [84381.406, -46.836769, -0.0001831, 0.00200340, -0.000000576, -0.0000000434]) * arcsec
    }

    /// N = R1(−(ε + Δε)) · R3(−Δψ) · R1(ε).
    static func nutationMatrix(meanObliquity epsilon: Double, dpsi: Double, deps: Double) -> Matrix3 {
        Matrix3.r1(-(epsilon + deps)) * Matrix3.r3(-dpsi) * Matrix3.r1(epsilon)
    }

    /// GMST − ERA, IAU 2006, radians.
    static func gmstPolynomial(_ t: Double) -> Double {
        horner(t, [0.014506, 4612.156534, 1.3915817, -0.00000044, -0.000029956, -0.0000000368]) * arcsec
    }

    /// Earth rotation angle (IAU 2000), radians in [0, 2π).
    static func earthRotationAngle(jdUT1: Double) -> Double {
        let days = jdUT1 - AstroConstants.j2000
        let fraction = days.truncatingRemainder(dividingBy: 1)
        return (2 * Double.pi * (fraction + 0.7790572732640 + 0.00273781191135448 * days)).wrappedToTwoPi
    }

    /// GMST by the IAU 1982 formula (as SGP4, Vallado and Skyfield use it), radians in [0, 2π).
    static func gmst1982(jdUT1: Double) -> Double {
        let t = (jdUT1 - AstroConstants.j2000) / AstroConstants.daysPerJulianCentury
        let seconds = 67_310.54841 + (8_640_184.812866 + (0.093104 - 6.2e-6 * t) * t) * t
        let dayFraction = jdUT1.truncatingRemainder(dividingBy: 1)
            + (seconds / AstroConstants.secondsPerDay).truncatingRemainder(dividingBy: 1)
        return (2 * Double.pi * dayFraction).wrappedToTwoPi
    }

    /// Nutation (Δψ, Δε) in radians from the 20 largest IAU 2000B luni-solar terms.
    static func nutation(_ t: Double) -> (dpsi: Double, deps: Double) {
        let turn = 1_296_000.0
        let l = horner(t, [485_868.249036, 1_717_915_923.2178, 31.8792, 0.051635, -0.00024470])
        let lp = horner(t, [1_287_104.79305, 129_596_581.0481, -0.5532, 0.000136, -0.00001149])
        let f = horner(t, [335_779.526232, 1_739_527_262.8478, -12.7512, -0.001037, 0.00000417])
        let d = horner(t, [1_072_260.70369, 1_602_961_601.2090, -6.3706, 0.006593, -0.00003169])
        let om = horner(t, [450_160.398036, -6_962_890.5431, 7.4722, 0.007702, -0.00005939])
        let args = [l, lp, f, d, om].map { $0.truncatingRemainder(dividingBy: turn) * arcsec }
        var dpsi = 0.0, deps = 0.0
        for term in nutationTerms {
            let arg = term.l * args[0] + term.lp * args[1] + term.f * args[2] + term.d * args[3] + term.om * args[4]
            let s = sin(arg), c = cos(arg)
            dpsi += (term.psiSin + term.psiSinRate * t) * s + term.psiCos * c
            deps += (term.epsCos + term.epsCosRate * t) * c + term.epsSin * s
        }
        let unit = 1e-7 * arcsec
        return (dpsi * unit, deps * unit)
    }

    /// Polynomial c₀ + c₁t + c₂t² + … by Horner's rule.
    static func horner(_ t: Double, _ coefficients: [Double]) -> Double {
        coefficients.reversed().reduce(0) { $0 * t + $1 }
    }
}

/// One luni-solar nutation term: multipliers of (l, l′, F, D, Ω) and amplitudes in 0.1 µas
/// (IERS Conventions 2003, table 5.3a; the first 20 rows of IAU 2000B).
struct NutationTerm: Hashable, Sendable {
    let l: Double, lp: Double, f: Double, d: Double, om: Double
    let psiSin: Double, psiSinRate: Double, psiCos: Double
    let epsCos: Double, epsCosRate: Double, epsSin: Double

    init(_ m: [Double], _ a: [Double]) {
        l = m[0]; lp = m[1]; f = m[2]; d = m[3]; om = m[4]
        psiSin = a[0]; psiSinRate = a[1]; psiCos = a[2]
        epsCos = a[3]; epsCosRate = a[4]; epsSin = a[5]
    }
}

let nutationTerms: [NutationTerm] = [
    NutationTerm([0, 0, 0, 0, 1], [-172_064_161, -174_666, 33_386, 92_052_331, 9_086, 15_377]),
    NutationTerm([0, 0, 2, -2, 2], [-13_170_906, -1_675, -13_696, 5_730_336, -3_015, -4_587]),
    NutationTerm([0, 0, 2, 0, 2], [-2_276_413, -234, 2_796, 978_459, -485, 1_374]),
    NutationTerm([0, 0, 0, 0, 2], [2_074_554, 207, -698, -897_492, 470, -291]),
    NutationTerm([0, 1, 0, 0, 0], [1_475_877, -3_633, 11_817, 73_871, -184, -1_924]),
    NutationTerm([0, 1, 2, -2, 2], [-516_821, 1_226, -524, 224_386, -677, -174]),
    NutationTerm([1, 0, 0, 0, 0], [711_159, 73, -872, -6_750, 0, 358]),
    NutationTerm([0, 0, 2, 0, 1], [-387_298, -367, 380, 200_728, 18, 318]),
    NutationTerm([1, 0, 2, 0, 2], [-301_461, -36, 816, 129_025, -63, 367]),
    NutationTerm([0, -1, 2, -2, 2], [215_829, -494, 111, -95_929, 299, 132]),
    NutationTerm([0, 0, 2, -2, 1], [128_227, 137, 181, -68_982, -9, 39]),
    NutationTerm([-1, 0, 2, 0, 2], [123_457, 11, 19, -53_311, 32, -4]),
    NutationTerm([-1, 0, 0, 2, 0], [156_994, 10, -168, -1_235, 0, 82]),
    NutationTerm([1, 0, 0, 0, 1], [63_110, 63, 27, -33_228, 0, -9]),
    NutationTerm([-1, 0, 0, 0, 1], [-57_976, -63, -189, 31_429, 0, -75]),
    NutationTerm([-1, 0, 2, 2, 2], [-59_641, -11, 149, 25_543, -11, 66]),
    NutationTerm([1, 0, 2, 0, 1], [-51_613, -42, 129, 26_366, 0, 78]),
    NutationTerm([-2, 0, 2, 0, 1], [45_893, 50, 31, -24_236, -10, 20]),
    NutationTerm([0, 0, 0, 2, 0], [63_384, 11, -150, -1_220, 0, 29]),
    NutationTerm([0, 0, 2, 2, 2], [-38_571, -1, 158, 16_452, -11, 68])
]
