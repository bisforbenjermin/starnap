import Foundation
import StarnapCore

extension SkyCandidate {
    /// The candidate moved from its `epoch` to `time` along a great circle, using `angularVelocity`.
    ///
    /// Spec (frozen by the tests):
    /// - The initial direction of motion is the tangent-plane vector
    ///   (azimuthal, altitude) = (`azimuthalRadiansPerSecond`, `altitudeRadiansPerSecond`) at `position`;
    ///   the arc length travelled is `angularVelocity.radiansPerSecond × (time − epoch)`. Negative
    ///   intervals move backwards. Motion follows the great circle, so it passes cleanly over the zenith.
    /// - `angularVelocity == nil` or zero: position unchanged.
    /// - The result has `epoch == time`. Every other field (including `angularVelocity`, uncertainties
    ///   and `position.refracted`) is copied unchanged; snapshots are refreshed long before the
    ///   direction of motion changes noticeably (|time − epoch| ≤ a few seconds).
    /// - Output azimuth is normalized to [0, 2π); altitude stays in [−π/2, π/2].
    public func extrapolated(to time: Date) -> SkyCandidate {
        var result = self
        result.epoch = time
        guard let velocity = angularVelocity, time != epoch else { return result }
        let speed = velocity.radiansPerSecond
        guard speed > 0 else { return result }

        // Rotate the horizontal axes so forward points along the initial azimuth.
        // In this frame the rising tangent is (−sin altitude, 0, cos altitude).
        let altitude = position.altitude.radians
        let arc = speed * time.timeIntervalSince(epoch)
        let radial = cos(arc)
        let tangent = sin(arc) / speed
        let rising = velocity.altitudeRadiansPerSecond * tangent
        let right = velocity.azimuthalRadiansPerSecond * tangent
        let forward = cos(altitude) * radial - sin(altitude) * rising
        let up = sin(altitude) * radial + cos(altitude) * rising

        let bearing = SkyAngle(radians: position.azimuth.radians + atan2(right, forward)).normalized
        // Adding a tiny negative remainder to a full turn can round back to 2π.
        result.position.azimuth = bearing.radians == 2 * Double.pi ? .zero : bearing
        result.position.altitude = SkyAngle(radians: atan2(up, hypot(forward, right)))
        return result
    }
}
