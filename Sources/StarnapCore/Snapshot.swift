import Foundation

/// Everything one provider computed for one observer at one instant. Published by providers OFF the
/// frame path; read by the frame path, which extrapolates each candidate to the display time.
public struct CandidateSnapshot: Hashable, Sendable, Codable {
    /// The provider's `sourceName`.
    public var source: String
    /// The observer the candidates were computed for.
    public var observer: Observer
    /// The instant the candidates' positions refer to (each candidate's `epoch` equals this).
    public var epoch: Date
    /// After this instant the frame path must ignore the snapshot (it is too old to extrapolate).
    /// Providers set it to roughly `epoch` + 2 × their refresh interval.
    public var validUntil: Date
    public var candidates: [SkyCandidate]

    public init(source: String, observer: Observer, epoch: Date, validUntil: Date, candidates: [SkyCandidate]) {
        self.source = source
        self.observer = observer
        self.epoch = epoch
        self.validUntil = validUntil
        self.candidates = candidates
    }

    /// True when the frame path may use this snapshot at `date`.
    public func isUsable(at date: Date) -> Bool { date <= validUntil }
}

/// A thread-safe "latest value" box: one writer publishes, any reader takes the newest value without
/// waiting. This is how asynchronous producers (providers, the detector, the pose estimator) hand
/// results to the synchronous frame path, which must never `await` (ADR 0006).
///
/// Reads and writes take a lock for a few nanoseconds and copy the value out; keep `Value` a value
/// type whose copy is cheap (arrays are copy-on-write, so publishing a new array is O(1) to read).
public final class LatestValue<Value: Sendable>: @unchecked Sendable {
    // Invariant: `storage` and `generation` are only touched while holding `lock`.
    private let lock = NSLock()
    private var storage: Value?
    private var generation: UInt64 = 0

    public init(_ initial: Value? = nil) {
        storage = initial
        if initial != nil { generation = 1 }
    }

    /// Replaces the current value. Never blocks for longer than a copy.
    public func publish(_ value: Value) {
        lock.lock()
        defer { lock.unlock() }
        storage = value
        generation &+= 1
    }

    /// The newest published value, or nil if nothing was published yet.
    public var value: Value? {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    /// The newest value and a counter that increases by one per `publish`, so a reader can tell
    /// whether anything changed since its last read without comparing values.
    public func read() -> (value: Value?, generation: UInt64) {
        lock.lock()
        defer { lock.unlock() }
        return (storage, generation)
    }
}
