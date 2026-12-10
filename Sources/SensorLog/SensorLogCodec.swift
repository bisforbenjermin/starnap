import Foundation
import StarnapCore

// Reader/writer for the sensor-log JSON Lines format (docs/SENSOR_LOG.md).
// Task T-004 implements this file against the disabled spec tests in Tests/SensorLogTests.

/// Why a sensor log could not be read or written. Line numbers are 1-based; the header is line 1.
public enum SensorLogError: Error, Hashable, Sendable {
    /// The data is empty or line 1 is not a header object.
    case missingHeader
    /// Line 1 has a `format` other than `SensorLogHeader.formatName`.
    case wrongFormat(String)
    /// The header's `version` is not one this reader understands.
    case unsupportedVersion(Int)
    /// A line is not valid JSON, has no `"type"`, or a known type fails to decode.
    case malformedLine(lineNumber: Int)
    /// A sample's `sensorTime` is smaller than the previous sample's.
    case timeWentBackwards(lineNumber: Int)
    /// Placeholder until T-004 lands.
    case notImplemented
}

/// Result of reading a log. Unknown sample types (from newer recorders) are skipped and counted, so
/// old readers can replay new logs as long as the version number did not change.
public struct SensorLogReadResult: Hashable, Sendable {
    public var log: SensorLog
    public var skippedUnknownSamples: Int

    public init(log: SensorLog, skippedUnknownSamples: Int) {
        self.log = log
        self.skippedUnknownSamples = skippedUnknownSamples
    }
}

/// Encodes and decodes `.sensorlog.jsonl` files. Pure Foundation; runs on Linux.
public enum SensorLogCodec {
    /// Reads a whole log. Blank lines (including the final newline) are ignored.
    public static func decode(_ data: Data) throws -> SensorLogReadResult {
        throw SensorLogError.notImplemented
    }

    /// Writes a log: header line, then one line per sample, each a compact JSON object with sorted
    /// keys, each terminated by "\n". Dates are RFC 3339 UTC with exactly three fractional digits.
    public static func encode(_ log: SensorLog) throws -> Data {
        throw SensorLogError.notImplemented
    }
}
