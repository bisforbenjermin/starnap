import Foundation

// Seamless-feed building blocks (docs/LIVE_FEED.md, F8 and F9). Pure Swift, Linux-testable.
// Implemented by tasks T-010 (OneEuroFilter) and T-011 (VisibilityHysteresis); P2b tunes parameters.

/// Speed-adaptive low-pass filter: Casiez, Roussel and Vogel, "1€ Filter: A Simple Speed-based
/// Low-pass Filter for Noisy Input in Interactive Systems", CHI 2012.
/// Low cutoff when the signal is slow (kills jitter), higher cutoff when it is fast (cuts lag).
public struct OneEuroFilter: Sendable {
    public struct Parameters: Sendable, Hashable {
        /// Cutoff frequency at zero speed, Hz. Lower = less jitter, more lag.
        public var minCutoff: Double
        /// How fast the cutoff grows with speed (per unit/s of the filtered signal; defaults assume
        /// screen points). Higher = less lag on fast motion. Defaults pass the spec tests; P2b tunes them.
        public var beta: Double
        /// Cutoff for the derivative estimate, Hz.
        public var derivativeCutoff: Double

        public init(minCutoff: Double = 1.0, beta: Double = 0.02, derivativeCutoff: Double = 1.0) {
            self.minCutoff = minCutoff
            self.beta = beta
            self.derivativeCutoff = derivativeCutoff
        }
    }

    public var parameters: Parameters
    private var previousValue: Double?
    private var previousDerivative: Double = 0
    private var previousTime: TimeInterval?

    public init(parameters: Parameters = Parameters()) {
        self.parameters = parameters
    }

    /// Filters one sample taken at `time` (seconds, monotonic). The first sample passes through.
    public mutating func filter(_ value: Double, at time: TimeInterval) -> Double {
        guard let last = previousValue, let lastTime = previousTime else {
            previousValue = value
            previousTime = time
            return value
        }
        let interval = time - lastTime
        guard interval > 0 else { return last }

        func alpha(cutoff: Double) -> Double {
            1 / (1 + 1 / (2 * Double.pi * cutoff * interval))
        }

        // Smooth the velocity estimate before adapting the position cutoff.
        let derivative = (value - last) / interval
        previousDerivative += alpha(cutoff: parameters.derivativeCutoff) * (derivative - previousDerivative)
        let cutoff = parameters.minCutoff + parameters.beta * abs(previousDerivative)
        let output = last + alpha(cutoff: cutoff) * (value - last)
        previousTime = time
        previousValue = output
        return output
    }

    /// Forget history, e.g. when a label is re-acquired after being off screen.
    public mutating func reset() {
        previousValue = nil
        previousDerivative = 0
        previousTime = nil
    }
}

/// Visibility with hysteresis and minimum dwell, so labels never flicker (F9).
/// A label becomes visible when `score ≥ enterThreshold` and hidden when `score < exitThreshold`,
/// and in either case only after the previous state has lasted at least `minimumDwell`.
public struct VisibilityHysteresis: Sendable {
    public var enterThreshold: Double
    public var exitThreshold: Double
    public var minimumDwell: TimeInterval
    public private(set) var isVisible: Bool = false
    private var lastChange: TimeInterval?

    public init(enterThreshold: Double, exitThreshold: Double, minimumDwell: TimeInterval = 0.5) {
        precondition(exitThreshold < enterThreshold, "exit must be below enter")
        self.enterThreshold = enterThreshold
        self.exitThreshold = exitThreshold
        self.minimumDwell = minimumDwell
    }

    /// Feeds the current score (e.g. brightness priority or association margin) and returns visibility.
    public mutating func update(score: Double, at time: TimeInterval) -> Bool {
        if let lastChange, time - lastChange < minimumDwell { return isVisible }

        let shouldChange = isVisible ? score < exitThreshold : score >= enterThreshold
        if shouldChange {
            isVisible.toggle()
            lastChange = time
        }
        return isVisible
    }
}
