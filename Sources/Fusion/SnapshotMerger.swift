import Foundation
import StarnapCore

// Task T-006 implements this file against the disabled spec tests in Tests/FusionTests/SnapshotMergerTests.swift.

/// Turns the latest snapshot from every provider into one list of candidates at the frame time.
public enum SnapshotMerger {
    /// Spec (frozen by the tests):
    /// 1. Drop every snapshot that is not usable at `time` (`CandidateSnapshot.isUsable(at:)`).
    /// 2. When the same `SkyObjectID` appears in several remaining snapshots, keep the candidate from
    ///    the snapshot with the latest `epoch`; on a tie, the one whose `source` sorts first.
    /// 3. Extrapolate every kept candidate to `time` (`SkyCandidate.extrapolated(to:)`).
    /// 4. Return them sorted by `id` (deterministic output for golden tests).
    public static func merge(_ snapshots: [CandidateSnapshot], at time: Date) -> [SkyCandidate] {
        fatalError("T-006: not implemented")
    }
}
