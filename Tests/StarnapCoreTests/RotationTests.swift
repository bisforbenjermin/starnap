import Foundation
import Testing
@testable import StarnapCore

private func close(_ a: Vector3, _ b: Vector3, _ tolerance: Double = 1e-12) -> Bool { (a - b).length < tolerance }

/// docs/COORDINATES.md §5.1, R(q) written out.
private func matrix(_ q: Quaternion) -> [[Double]] {
    let w = q.w, x = q.x, y = q.y, z = q.z
    return [[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
            [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
            [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]]
}

private func apply(_ m: [[Double]], _ v: Vector3) -> Vector3 {
    Vector3(m[0][0] * v.x + m[0][1] * v.y + m[0][2] * v.z,
            m[1][0] * v.x + m[1][1] * v.y + m[1][2] * v.z,
            m[2][0] * v.x + m[2][1] * v.y + m[2][2] * v.z)
}

@Suite("Quaternion convention (COORDINATES.md §5)")
struct RotationTests {
    let x = Vector3(1, 0, 0), y = Vector3(0, 1, 0), z = Vector3(0, 0, 1)

    @Test func axisAngleIsRightHanded() {
        let q = Quaternion(axis: z, angle: SkyAngle(degrees: 90))
        #expect(close(q.rotate(x), y))  // 90° about z maps x̂ to ŷ
        #expect(close(q.rotate(y), Vector3(-1, 0, 0)))
        #expect(close(Quaternion(axis: x, angle: SkyAngle(degrees: 90)).rotate(y), z))
        #expect(close(Quaternion(axis: y, angle: SkyAngle(degrees: 90)).rotate(z), x))
        #expect(abs(q.w - cos(Double.pi / 4)) < 1e-15 && abs(q.z - sin(Double.pi / 4)) < 1e-15)
        #expect(Quaternion(axis: Vector3(0, 0, 0), angle: SkyAngle(degrees: 30)) == .identity)
    }

    @Test func rotateMatchesTheDocumentedMatrix() {
        let q = Quaternion(axis: Vector3(1, -2, 0.5), angle: SkyAngle(degrees: 73))
        for v in [x, y, z, Vector3(0.3, -0.7, 2)] {
            #expect(close(q.rotate(v), apply(matrix(q), v)))
        }
    }

    /// aToC = bToC ⊗ aToB: the right-hand factor applies first.
    @Test func compositionOrder() {
        let aToB = Quaternion(axis: z, angle: SkyAngle(degrees: 90))
        let bToC = Quaternion(axis: x, angle: SkyAngle(degrees: 90))
        let aToC = bToC * aToB
        for v in [x, y, z, Vector3(1, 2, 3)] {
            #expect(close(aToC.rotate(v), bToC.rotate(aToB.rotate(v))))
        }
        #expect(close(aToC.rotate(x), z))  // x → y (about z), then y → z (about x)
        #expect(!close((aToB * bToC).rotate(x), z))
    }

    @Test func conjugateInvertsAndAngleIgnoresSign() {
        let q = Quaternion(axis: Vector3(0.2, 0.9, -0.4), angle: SkyAngle(degrees: 140))
        let v = Vector3(-1.5, 0.25, 4)
        #expect(close(q.conjugate.rotate(q.rotate(v)), v))
        let negated = Quaternion(w: -q.w, x: -q.x, y: -q.y, z: -q.z)
        #expect(close(negated.rotate(v), q.rotate(v)))
        #expect(q.angle(to: negated).radians < 1e-7)
        let r = Quaternion(axis: Vector3(1, 1, 1), angle: SkyAngle(degrees: 25)) * q
        #expect(abs(q.angle(to: r).degrees - 25) < 1e-9)
        #expect(abs(Quaternion(w: 2, x: 0, y: 0, z: 0).normalized.w - 1) < 1e-15)
        #expect(Quaternion(w: 0, x: 0, y: 0, z: 0).normalized == .identity)
    }

    /// The fixed rotations of §5.2, as written in the spec, map each frame's axes to ENU as stated.
    @Test func deviceFrameConstantsMapAxesAsDocumented() {
        let half = sqrt(0.5)
        let magneticToENU = Quaternion(w: half, x: 0, y: 0, z: half)  // CoreMotion xTrueNorthZVertical
        #expect(close(magneticToENU.rotate(x), y))  // north
        #expect(close(magneticToENU.rotate(y), Vector3(-1, 0, 0)))  // west
        #expect(close(magneticToENU.rotate(z), z))  // up
        let arWorldToENU = Quaternion(w: half, x: half, y: 0, z: 0)  // ARKit gravityAndHeading
        #expect(close(arWorldToENU.rotate(x), x))  // east
        #expect(close(arWorldToENU.rotate(y), z))  // up
        #expect(close(arWorldToENU.rotate(z), Vector3(0, -1, 0)))  // south
    }

    /// Back-camera axes in the device frame per interface orientation (§5.2 table): each is a
    /// proper rotation (right-handed) and looks out of the back of the phone (−z_D).
    @Test func cameraTableIsRightHanded() {
        let table: [(right: Vector3, down: Vector3)] = [
            (x, y * -1),  // portrait
            (x * -1, y),  // portraitUpsideDown
            (y * -1, x * -1),  // landscapeRight
            (y, x)  // landscapeLeft
        ]
        for (right, down) in table {
            #expect(close(right.cross(down), z * -1))
        }
    }

    @Test func horizontalUnitVectorConvention() {
        let east = Horizontal(azimuth: SkyAngle(degrees: 90), altitude: SkyAngle(degrees: 0), refracted: false)
        #expect(close(east.unitVectorENU, x))
        let north = Horizontal(azimuth: SkyAngle(degrees: 0), altitude: SkyAngle(degrees: 30), refracted: false)
        #expect(close(north.unitVectorENU, Vector3(0, cos(Double.pi / 6), 0.5)))
        let west = Horizontal(enu: Vector3(-2, 0, 0), refracted: true)
        #expect(abs(west.azimuth.degrees - 270) < 1e-12 && west.refracted)
        let zenith = Horizontal(enu: z, refracted: false)
        #expect(zenith.azimuth.radians == 0 && abs(zenith.altitude.degrees - 90) < 1e-12)
        let a = Horizontal(azimuth: SkyAngle(degrees: 10), altitude: SkyAngle(degrees: 20), refracted: false)
        let b = Horizontal(azimuth: SkyAngle(degrees: 370), altitude: SkyAngle(degrees: 20.5), refracted: false)
        #expect(abs(a.separation(from: b).degrees - 0.5) < 1e-9)
        let back = Horizontal(enu: a.unitVectorENU, refracted: false)
        #expect(abs(back.azimuth.degrees - 10) < 1e-9 && abs(back.altitude.degrees - 20) < 1e-9)
    }
}
