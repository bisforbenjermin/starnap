import Foundation
import Testing
import StarnapCore
@testable import SensorLog

// Spec tests for T-004 (sensor-log reader/writer). Format: docs/SENSOR_LOG.md.
// Enable each test by removing its `.disabled(...)` trait; do not change the assertions.

@Suite("Sensor log format")
struct SensorLogTests {
    static func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    static func lines(_ lines: [String]) -> Data { Data((lines.joined(separator: "\n") + "\n").utf8) }

    static let header: String = #"{"appBuild":"t","deviceModel":"x","format":"starnap-sensorlog","osVersion":"18.2","#
        + #""recordedAt":"2026-12-10T06:00:00.000Z","sensorTimeAtRecordedAt":10,"timeSource":"device-clock","version":1}"#

    @Test
    func decodesMinimalFixture() throws {
        let result = try SensorLogCodec.decode(try Self.fixture("minimal.sensorlog.jsonl"))
        let log = result.log
        #expect(result.skippedUnknownSamples == 0)
        #expect(log.header.format == SensorLogHeader.formatName)
        #expect(log.header.version == 1)
        #expect(log.header.deviceModel == "iPhone14,2")
        #expect(log.header.clockOffsetSeconds == 0.012)
        #expect(log.samples.map(\.typeName) == ["orientation", "location", "heading", "motion", "camera", "annotation"])
        #expect(log.samples.map(\.sensorTime) == [1000.5, 1000.6, 1000.7, 1000.71, 1000.72, 1000.8])

        guard case .location(let fix) = log.samples[1] else { Issue.record("sample 2 is not a location"); return }
        #expect(abs(fix.latitude.radians - 0.898448) < 1e-12)
        #expect(fix.ellipsoidalHeightMeters == 46.2)
        #expect(abs(fix.timestamp.timeIntervalSince(log.header.recordedAt) - 0.05) < 1e-6)

        guard case .camera(let frame) = log.samples[4] else { Issue.record("sample 5 is not a camera frame"); return }
        #expect(frame.cameraTransform.count == 16)
        #expect(frame.intrinsics == [1500, 0, 0, 0, 1500, 0, 960, 720, 1])

        guard case .annotation(let note) = log.samples[5] else { Issue.record("sample 6 is not an annotation"); return }
        #expect(note.target == SkyObjectID.hip(11767))
        #expect(note.imagePoint == nil)

        #expect(abs(log.utc(atSensorTime: 1001.5).timeIntervalSince(log.header.recordedAt) - 1.0) < 1e-9)
    }

    @Test
    func encodeThenDecodeRoundTrips() throws {
        let original = try SensorLogCodec.decode(try Self.fixture("minimal.sensorlog.jsonl")).log
        let encoded = try SensorLogCodec.encode(original)
        #expect(try SensorLogCodec.decode(encoded).log == original)
    }

    @Test
    func encodedLayout() throws {
        let original = try SensorLogCodec.decode(try Self.fixture("minimal.sensorlog.jsonl")).log
        let text = try #require(String(bytes: try SensorLogCodec.encode(original), encoding: .utf8))
        #expect(text.hasSuffix("\n"))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        #expect(lines.count == 7)
        #expect(lines.first?.hasPrefix(#"{"appBuild":"#) == true)
        #expect(lines.first?.contains(#""recordedAt":"2026-12-10T06:00:00.000Z""#) == true)
        #expect(lines.allSatisfy { $0.hasPrefix("{") && $0.hasSuffix("}") && !$0.contains(": ") })
        #expect(lines.dropFirst().allSatisfy { $0.contains(#""type":""#) })
    }

    @Test
    func rejectsUnsupportedVersion() {
        let data = Self.lines([Self.header.replacingOccurrences(of: #""version":1"#, with: #""version":2"#)])
        #expect(throws: SensorLogError.unsupportedVersion(2)) { try SensorLogCodec.decode(data) }
    }

    @Test
    func rejectsMissingOrForeignHeader() {
        let foreign = Self.header.replacingOccurrences(of: "starnap-sensorlog", with: "other-log")
        #expect(throws: SensorLogError.wrongFormat("other-log")) { try SensorLogCodec.decode(Self.lines([foreign])) }
        #expect(throws: SensorLogError.missingHeader) { try SensorLogCodec.decode(Data()) }
        let sampleFirst = #"{"cameraPosition":"back","interfaceOrientation":"portrait","sensorTime":10,"type":"orientation"}"#
        #expect(throws: SensorLogError.missingHeader) { try SensorLogCodec.decode(Self.lines([sampleFirst])) }
    }

    @Test
    func skipsUnknownSampleTypes() throws {
        let data = Self.lines([
            Self.header,
            #"{"points":[1,2,3],"sensorTime":10.1,"type":"lidar"}"#,
            #"{"cameraPosition":"back","interfaceOrientation":"portrait","sensorTime":10.2,"type":"orientation"}"#
        ])
        let result = try SensorLogCodec.decode(data)
        #expect(result.skippedUnknownSamples == 1)
        #expect(result.log.samples.map(\.typeName) == ["orientation"])
    }

    @Test
    func rejectsMalformedAndBackwardsLines() {
        let ok10 = #"{"cameraPosition":"back","interfaceOrientation":"portrait","sensorTime":10,"type":"orientation"}"#
        let ok9 = #"{"cameraPosition":"back","interfaceOrientation":"portrait","sensorTime":9,"type":"orientation"}"#
        let missingField = #"{"interfaceOrientation":"portrait","sensorTime":11,"type":"orientation"}"#
        #expect(throws: SensorLogError.timeWentBackwards(lineNumber: 3)) {
            try SensorLogCodec.decode(Self.lines([Self.header, ok10, ok9]))
        }
        #expect(throws: SensorLogError.malformedLine(lineNumber: 3)) {
            try SensorLogCodec.decode(Self.lines([Self.header, ok10, missingField]))
        }
        #expect(throws: SensorLogError.malformedLine(lineNumber: 2)) {
            try SensorLogCodec.decode(Self.lines([Self.header, "not json"]))
        }
    }

    @Test
    func acceptsWholeSecondsAndEqualTimes() throws {
        let header = Self.header.replacingOccurrences(of: ".000Z", with: "Z")
        let row = #"{"type":"annotation","sensorTime":10,"kind":"note","note":"a/b"}"#
        let log = try SensorLogCodec.decode(Self.lines([header, row, "", row])).log
        #expect(log.samples.count == 2)
        let encoded = try #require(String(bytes: try SensorLogCodec.encode(log), encoding: .utf8))
        #expect(encoded.hasPrefix(Self.header))
        #expect(encoded.contains(#"{"kind":"note","note":"a/b","sensorTime":10,"type":"annotation"}"#))
    }

    @Test
    func countsPhysicalLinesAcrossBlanksAndUnknownTypes() {
        let data = Self.lines([Self.header, "", #"{"type":"future"}"#, " ", "{}"])
        #expect(throws: SensorLogError.malformedLine(lineNumber: 5)) {
            try SensorLogCodec.decode(data)
        }
    }
}
