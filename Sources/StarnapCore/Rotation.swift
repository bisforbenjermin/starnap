import Foundation

// Rotation and direction conventions, fixed by P1b in docs/COORDINATES.md sections 1 and 5:
// - Quaternions are Hamilton, w first, and rotate vectors actively: v' = q ⊗ (0, v) ⊗ q*.
// - A quaternion named `aToB` maps coordinates in frame A to coordinates of the same vector in
//   frame B; compose with `aToC = bToC * aToB` (the right-hand factor applies first).
// - ENU is x = East, y = North, z = Up; azimuth from true north, clockwise.

extension Quaternion {
    /// Right-handed rotation by `angle` about `axis` (normalized here). A zero axis gives `identity`.
    public init(axis: Vector3, angle: SkyAngle) {
        let length = axis.length
        guard length > 0 else {
            self = .identity
            return
        }
        let half = angle.radians / 2
        let scale = sin(half) / length
        self.init(w: cos(half), x: axis.x * scale, y: axis.y * scale, z: axis.z * scale)
    }

    /// Hamilton product `lhs ⊗ rhs`: the rotation `rhs` followed by the rotation `lhs`.
    public static func * (lhs: Quaternion, rhs: Quaternion) -> Quaternion {
        Quaternion(w: lhs.w * rhs.w - lhs.x * rhs.x - lhs.y * rhs.y - lhs.z * rhs.z,
                   x: lhs.w * rhs.x + lhs.x * rhs.w + lhs.y * rhs.z - lhs.z * rhs.y,
                   y: lhs.w * rhs.y - lhs.x * rhs.z + lhs.y * rhs.w + lhs.z * rhs.x,
                   z: lhs.w * rhs.z + lhs.x * rhs.y - lhs.y * rhs.x + lhs.z * rhs.w)
    }

    /// The inverse rotation of a unit quaternion: `aToB.conjugate` is `bToA`.
    public var conjugate: Quaternion { Quaternion(w: w, x: -x, y: -y, z: -z) }

    /// Euclidean norm (1 for a rotation).
    public var norm: Double { (w * w + x * x + y * y + z * z).squareRoot() }

    /// Unit-length copy; `identity` for a zero quaternion.
    public var normalized: Quaternion {
        let n = norm
        guard n > 0 else { return .identity }
        return Quaternion(w: w / n, x: x / n, y: y / n, z: z / n)
    }

    /// `v` rotated actively by this unit quaternion. For `aToB`, maps A-coordinates to B-coordinates.
    public func rotate(_ v: Vector3) -> Vector3 {
        // v' = v + w·t + u × t with u = (x, y, z) and t = 2 u × v (expansion of q ⊗ (0, v) ⊗ q*).
        let u = Vector3(x, y, z)
        let t = u.cross(v) * 2
        return v + t * w + u.cross(t)
    }

    /// Angle of the rotation between two attitudes, in [0, π]. Independent of the q / −q sign.
    public func angle(to other: Quaternion) -> SkyAngle {
        let dot = abs(w * other.w + x * other.x + y * other.y + z * other.z) / (norm * other.norm)
        return SkyAngle(radians: 2 * acos(min(1, dot)))
    }
}

extension Horizontal {
    /// Unit vector of this direction in the observer's ENU frame:
    /// (sin az cos alt, cos az cos alt, sin alt).
    public var unitVectorENU: Vector3 {
        let cosAlt = cos(altitude.radians)
        return Vector3(sin(azimuth.radians) * cosAlt, cos(azimuth.radians) * cosAlt, sin(altitude.radians))
    }

    /// Direction of a non-zero ENU vector. Azimuth is in [0, 2π) (0 at the zenith and nadir).
    public init(enu v: Vector3, refracted: Bool) {
        var azimuth = atan2(v.x, v.y)
        if azimuth < 0 { azimuth += 2 * Double.pi }
        if azimuth >= 2 * Double.pi { azimuth = 0 }
        let altitude = atan2(v.z, (v.x * v.x + v.y * v.y).squareRoot())
        self.init(azimuth: SkyAngle(radians: azimuth), altitude: SkyAngle(radians: altitude), refracted: refracted)
    }

    /// Great-circle angle between two directions (robust for small and large separations).
    public func separation(from other: Horizontal) -> SkyAngle {
        let a = unitVectorENU, b = other.unitVectorENU
        return SkyAngle(radians: atan2(a.cross(b).length, a.dot(b)))
    }
}
