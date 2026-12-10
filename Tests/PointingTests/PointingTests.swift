import Foundation
import Testing
import StarnapCore
@testable import Pointing

@Suite("Pointing")
struct PointingTests {
    @Test(.disabled("P2a: replayed sensor log points at Polaris within heading uncertainty"))
    func replayedSensorLogPointsAtPolarisWithinHeadingUncertainty() {}

    @Test(.disabled("P2a: project then unproject round trips"))
    func projectThenUnprojectRoundTrips() {}

    @Test func fieldOfViewFromIntrinsics() {
        // fx = width / 2 gives exactly 90° horizontally; fy = height / 2 gives 90° vertically.
        let intrinsics = CameraIntrinsics(focalLengthXPixels: 960, focalLengthYPixels: 720,
                                          principalPointXPixels: 960, principalPointYPixels: 720,
                                          imageWidthPixels: 1920, imageHeightPixels: 1440)
        #expect(abs(intrinsics.horizontalFOV.degrees - 90) < 1e-9)
        #expect(abs(intrinsics.verticalFOV.degrees - 90) < 1e-9)
    }

    @Test func poseRoundTripsThroughJSON() throws {
        let pose = CameraPose(
            cameraToENU: .identity,
            intrinsics: CameraIntrinsics(focalLengthXPixels: 1500, focalLengthYPixels: 1500, principalPointXPixels: 720,
                                         principalPointYPixels: 960, imageWidthPixels: 1440, imageHeightPixels: 1920),
            headingUncertainty: SkyAngle(degrees: 10), tiltUncertainty: SkyAngle(degrees: 0.5),
            headingReference: .compass, timestamp: Date(timeIntervalSince1970: 1_800_000_000))
        let decoded = try JSONDecoder().decode(CameraPose.self, from: JSONEncoder().encode(pose))
        #expect(decoded == pose)
    }
}
