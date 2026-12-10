import Foundation
import StarnapCore

// Task T-005 implements this file against the disabled spec tests in Tests/FusionTests/ExtrapolationTests.swift.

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
        fatalError("T-005: not implemented")
    }
}
