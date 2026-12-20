import Foundation
import StarnapCore

// Reader/writer for the sensor-log JSON Lines format (docs/SENSOR_LOG.md).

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
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: text) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid RFC 3339 date")
            }
            return date
        }

        var header: SensorLogHeader?
        var samples: [SensorSample] = []
        var skipped = 0
        for (index, line) in data.split(separator: 10, omittingEmptySubsequences: false).enumerated() {
            if line.allSatisfy({ $0 == 32 || $0 == 9 || $0 == 13 }) { continue }
            if header == nil {
                header = try decodeHeader(line, using: decoder)
                continue
            }
            guard let row = try? decoder.decode(SampleLine.self, from: line) else {
                throw SensorLogError.malformedLine(lineNumber: index + 1)
            }
            guard let sample = row.sample else {
                skipped += 1
                continue
            }
            if let previous = samples.last, sample.sensorTime < previous.sensorTime {
                throw SensorLogError.timeWentBackwards(lineNumber: index + 1)
            }
            samples.append(sample)
        }
        guard let header else { throw SensorLogError.missingHeader }
        return SensorLogReadResult(log: SensorLog(header: header, samples: samples), skippedUnknownSamples: skipped)
    }

    private static func decodeHeader(_ line: Data, using decoder: JSONDecoder) throws -> SensorLogHeader {
        guard let value = try? decoder.decode(SensorLogHeader.self, from: line) else {
            throw SensorLogError.missingHeader
        }
        guard value.format == SensorLogHeader.formatName else { throw SensorLogError.wrongFormat(value.format) }
        guard value.version == SensorLogHeader.currentVersion else {
            throw SensorLogError.unsupportedVersion(value.version)
        }
        return value
    }

    /// Writes a log: header line, then one line per sample, each a compact JSON object with sorted
    /// keys, each terminated by "\n". Dates are RFC 3339 UTC with exactly three fractional digits.
    public static func encode(_ log: SensorLog) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        var data = try encoder.encode(log.header)
        data.append(10)
        for sample in log.samples {
            data.append(try encoder.encode(SampleLine(sample)))
            data.append(10)
        }
        return data
    }
}

// Share the keyed container with the payload so the discriminator stays at the top level.
private struct SampleLine: Codable {
    enum Keys: String, CodingKey { case type }
    let sample: SensorSample?

    init(_ sample: SensorSample) {
        self.sample = sample
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        switch try fields.decode(String.self, forKey: .type) {
        case "motion": sample = .motion(try MotionSample(from: decoder))
        case "camera": sample = .camera(try CameraSample(from: decoder))
        case "location": sample = .location(try LocationSample(from: decoder))
        case "heading": sample = .heading(try HeadingSample(from: decoder))
        case "orientation": sample = .orientation(try OrientationSample(from: decoder))
        case "annotation": sample = .annotation(try AnnotationSample(from: decoder))
        default: sample = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        guard let sample else { return }
        var fields = encoder.container(keyedBy: Keys.self)
        try fields.encode(sample.typeName, forKey: .type)
        switch sample {
        case .motion(let value): try value.encode(to: encoder)
        case .camera(let value): try value.encode(to: encoder)
        case .location(let value): try value.encode(to: encoder)
        case .heading(let value): try value.encode(to: encoder)
        case .orientation(let value): try value.encode(to: encoder)
        case .annotation(let value): try value.encode(to: encoder)
        }
    }
}
