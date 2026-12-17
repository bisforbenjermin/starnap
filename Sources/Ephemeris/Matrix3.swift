import Foundation
import StarnapCore

/// Row-major 3×3 matrix for frame rotations. Internal: the public API speaks `Vector3` and `SkyAngle`.
struct Matrix3: Hashable, Sendable {
    var m00: Double, m01: Double, m02: Double
    var m10: Double, m11: Double, m12: Double
    var m20: Double, m21: Double, m22: Double

    init(_ m00: Double, _ m01: Double, _ m02: Double,
         _ m10: Double, _ m11: Double, _ m12: Double,
         _ m20: Double, _ m21: Double, _ m22: Double) {
        self.m00 = m00; self.m01 = m01; self.m02 = m02
        self.m10 = m10; self.m11 = m11; self.m12 = m12
        self.m20 = m20; self.m21 = m21; self.m22 = m22
    }

    /// Matrix whose rows are the given vectors.
    init(rows r0: Vector3, _ r1: Vector3, _ r2: Vector3) {
        self.init(r0.x, r0.y, r0.z, r1.x, r1.y, r1.z, r2.x, r2.y, r2.z)
    }

    static let identity = Matrix3(1, 0, 0, 0, 1, 0, 0, 0, 1)

    /// Frame rotation about x by `angle` radians (R1 in docs/COORDINATES.md §3).
    static func r1(_ angle: Double) -> Matrix3 {
        let c = cos(angle), s = sin(angle)
        return Matrix3(1, 0, 0, 0, c, s, 0, -s, c)
    }

    /// Frame rotation about y (R2).
    static func r2(_ angle: Double) -> Matrix3 {
        let c = cos(angle), s = sin(angle)
        return Matrix3(c, 0, -s, 0, 1, 0, s, 0, c)
    }

    /// Frame rotation about z (R3).
    static func r3(_ angle: Double) -> Matrix3 {
        let c = cos(angle), s = sin(angle)
        return Matrix3(c, s, 0, -s, c, 0, 0, 0, 1)
    }

    var transposed: Matrix3 {
        Matrix3(m00, m10, m20, m01, m11, m21, m02, m12, m22)
    }

    static func * (a: Matrix3, b: Matrix3) -> Matrix3 {
        Matrix3(a.m00 * b.m00 + a.m01 * b.m10 + a.m02 * b.m20,
                a.m00 * b.m01 + a.m01 * b.m11 + a.m02 * b.m21,
                a.m00 * b.m02 + a.m01 * b.m12 + a.m02 * b.m22,
                a.m10 * b.m00 + a.m11 * b.m10 + a.m12 * b.m20,
                a.m10 * b.m01 + a.m11 * b.m11 + a.m12 * b.m21,
                a.m10 * b.m02 + a.m11 * b.m12 + a.m12 * b.m22,
                a.m20 * b.m00 + a.m21 * b.m10 + a.m22 * b.m20,
                a.m20 * b.m01 + a.m21 * b.m11 + a.m22 * b.m21,
                a.m20 * b.m02 + a.m21 * b.m12 + a.m22 * b.m22)
    }

    static func * (a: Matrix3, v: Vector3) -> Vector3 {
        Vector3(a.m00 * v.x + a.m01 * v.y + a.m02 * v.z,
                a.m10 * v.x + a.m11 * v.y + a.m12 * v.z,
                a.m20 * v.x + a.m21 * v.y + a.m22 * v.z)
    }

    /// `selfᵀ · v` without building the transpose.
    func transposedTimes(_ v: Vector3) -> Vector3 {
        Vector3(m00 * v.x + m10 * v.y + m20 * v.z,
                m01 * v.x + m11 * v.y + m21 * v.z,
                m02 * v.x + m12 * v.y + m22 * v.z)
    }

    /// Rows as nested arrays, for comparing with fixtures.
    var rows: [[Double]] { [[m00, m01, m02], [m10, m11, m12], [m20, m21, m22]] }
}

/// Physical and astronomical constants used across the module.
enum AstroConstants {
    static let j2000 = 2_451_545.0
    static let daysPerJulianCentury = 36_525.0
    static let daysPerJulianYear = 365.25
    static let secondsPerDay = 86_400.0
    static let mjdOffset = 2_400_000.5
    static let arcsecondsToRadians = Double.pi / 648_000
    static let masToRadians = Double.pi / 648_000_000
    static let degreesToRadians = Double.pi / 180
    static let speedOfLightKmPerSecond = 299_792.458
    static let astronomicalUnitKm = 149_597_870.7
    /// Rate of the Earth rotation angle, rad/s (IAU 2000: 2π · 1.00273781191135448 / 86400 s).
    static let earthRotationRate = 7.292115146706979e-5
    /// Rate of GMST 1982 (TEME → PEF), rad/s.
    static let gmst1982Rate = 7.2921158553e-5
    /// TT − TAI, seconds.
    static let ttMinusTAI = 32.184
}

extension Double {
    /// This angle in radians wrapped to [0, 2π).
    var wrappedToTwoPi: Double {
        let twoPi = 2 * Double.pi
        var r = truncatingRemainder(dividingBy: twoPi)
        if r < 0 { r += twoPi }
        return r >= twoPi ? 0 : r
    }
}
