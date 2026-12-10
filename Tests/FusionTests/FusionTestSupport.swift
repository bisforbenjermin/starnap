import Foundation
import StarnapCore

/// Builders shared by the Fusion spec tests.
enum FusionFixtures {
    static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    static let greenwich = Observer(latitude: SkyAngle(degrees: 51.4769), longitude: SkyAngle(degrees: -0.0005),
                                    heightMeters: 46, horizontalAccuracyMeters: 5)

    static func candidate(_ rawID: String, azimuthDegrees: Double, altitudeDegrees: Double,
                          velocity: AngularVelocity? = nil, epoch: Date = FusionFixtures.t0, name: String = "test") -> SkyCandidate {
        guard let id = SkyObjectID(rawValue: rawID) else { preconditionFailure("bad test id \(rawID)") }
        return SkyCandidate(
            id: id, kind: .satellite, displayName: name,
            position: Horizontal(azimuth: SkyAngle(degrees: azimuthDegrees), altitude: SkyAngle(degrees: altitudeDegrees),
                                 refracted: false),
            epoch: epoch, angularVelocity: velocity, rangeMeters: 420_000, magnitude: -3.5,
            positionalUncertainty: SkyAngle(degrees: 0.1), alongTrackUncertainty: SkyAngle(degrees: 0.4),
            expectedVisibility: .visible,
            provenance: Provenance(subject: id, method: .orbitPropagation, source: "fixture", dataTimestamp: epoch,
                                   confidence: 0.9, rationale: "fixture"))
    }

    static func snapshot(_ source: String, epoch: Date, validFor seconds: TimeInterval,
                         _ candidates: [SkyCandidate]) -> CandidateSnapshot {
        CandidateSnapshot(source: source, observer: greenwich, epoch: epoch,
                          validUntil: epoch.addingTimeInterval(seconds), candidates: candidates)
    }
}
