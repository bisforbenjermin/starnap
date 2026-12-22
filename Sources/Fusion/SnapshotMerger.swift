import Foundation
import StarnapCore

/// Turns the latest snapshot from every provider into one list of candidates at the frame time.
public enum SnapshotMerger {
    /// Spec (frozen by the tests):
    /// 1. Drop every snapshot that is not usable at `time` (`CandidateSnapshot.isUsable(at:)`).
    /// 2. When the same `SkyObjectID` appears in several remaining snapshots, keep the candidate from
    ///    the snapshot with the latest `epoch`; on a tie, the one whose `source` sorts first.
    /// 3. Extrapolate every kept candidate to `time` (`SkyCandidate.extrapolated(to:)`).
    /// 4. Return them sorted by `id` (deterministic output for golden tests).
    public static func merge(_ snapshots: [CandidateSnapshot], at time: Date) -> [SkyCandidate] {
        let usable = snapshots.filter { $0.isUsable(at: time) && !$0.candidates.isEmpty }
        let count = usable.reduce(0) { $0 + $1.candidates.count }
        // Catalogs often publish sorted IDs in separate namespaces. If the ranges
        // are strictly ordered, concatenation already provides uniqueness and order.
        let ordered = usable.sorted { $0.candidates[0].id < $1.candidates[0].id }
        if let merged = mergeOrdered(ordered, count: count, at: time) { return merged }

        // Visit overlapping or unsorted providers in priority order so each ID wins once.
        let prioritized = usable.sorted {
            $0.epoch == $1.epoch ? $0.source < $1.source : $0.epoch > $1.epoch
        }
        var seen = Set<SkyObjectID>(minimumCapacity: count)
        var merged: [SkyCandidate] = []
        merged.reserveCapacity(count)
        for snapshot in prioritized {
            for candidate in snapshot.candidates where seen.insert(candidate.id).inserted {
                merged.append(candidate.extrapolated(to: time))
            }
        }
        merged.sort { precedes($0.id, $1.id) }
        return merged
    }

    // SkyObjectID orders by "namespace:value". Skip constructing both strings
    // when the prefixes are identical, as they usually are within one catalog.
    private static func precedes(_ lhs: SkyObjectID, _ rhs: SkyObjectID) -> Bool {
        lhs.namespace == rhs.namespace ? lhs.value < rhs.value : lhs < rhs
    }

    private static func mergeOrdered(_ snapshots: [CandidateSnapshot], count: Int, at time: Date) -> [SkyCandidate]? {
        var merged: [SkyCandidate] = []
        merged.reserveCapacity(count)
        for snapshot in snapshots {
            merged.append(contentsOf: snapshot.candidates)
        }

        // Project in place on the result array, leaving the provider snapshots untouched.
        let ordered = merged.withUnsafeMutableBufferPointer { candidates in
            var previous: SkyObjectID?
            for index in candidates.indices {
                let id = candidates[index].id
                if let previous, !precedes(previous, id) { return false }
                previous = id
                if candidates[index].angularVelocity == nil {
                    // A fixed object only needs its epoch advanced.
                    candidates[index].epoch = time
                } else {
                    candidates[index] = candidates[index].extrapolated(to: time)
                }
            }
            return true
        }
        return ordered ? merged : nil
    }
}
