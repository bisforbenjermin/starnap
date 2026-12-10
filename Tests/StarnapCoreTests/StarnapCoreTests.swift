import Foundation
import Testing
@testable import StarnapCore

@Suite("StarnapCore basics")
struct StarnapCoreTests {
    @Test func degreesRoundTrip() {
        let a = SkyAngle(degrees: 123.456)
        #expect(abs(a.degrees - 123.456) < 1e-12)
    }

    @Test func normalizationWrapsNegative() {
        let a = SkyAngle(degrees: -90).normalized
        #expect(abs(a.degrees - 270) < 1e-9)
    }

    @Test func crossProductIsRightHanded() {
        let z = Vector3(1, 0, 0).cross(Vector3(0, 1, 0))
        #expect(z == Vector3(0, 0, 1))
    }

    @Test func dataAge() throws {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let p = Provenance(subject: try #require(SkyObjectID.norad(25544)), method: .orbitPropagation,
                           source: "test", dataTimestamp: t0, confidence: 0.9, rationale: "")
        #expect(p.dataAge(at: Date(timeIntervalSince1970: 1_060)) == 60)
    }

    @Test func angularSpeedCombinesComponents() {
        let v = AngularVelocity(azimuthalRadiansPerSecond: 3e-3, altitudeRadiansPerSecond: 4e-3)
        #expect(abs(v.radiansPerSecond - 5e-3) < 1e-15)
    }
}

@Suite("Object ids")
struct SkyObjectIDTests {
    static let uuid = "6f1c2c4e-8a7b-4d3e-9f10-2b3c4d5e6f70"
    static let recordHash: String = String(repeating: "ab", count: 32)

    static let canonical: [String] = [
        "hip:11767", "hip:1", "body:jupiter", "body:moon", "dso:m31", "dso:ngc224", "dso:ic434",
        "con:UMa", "con:TrA", "norad:25544", "norad:100001", "norad:270000123", "icao:a1b2c3",
        "icao:~a1b2c3", "cv:" + uuid, "sighting:" + uuid, "record:" + recordHash
    ]

    static let nonCanonical: [String] = [
        "", "11767", "hip:", "hip:011767", "hip:1234567", "hip:12a", "HIP:11767", "star:11767",
        "body:Jupiter", "body:", "dso:M31", "dso:ngc0224", "dso:messier31", "con:uma", "con:UMaj",
        "norad:025544", "norad:0", "norad:-5", "norad:1234567890", "icao:A1B2C3", "icao:a1b2c", "icao:a1b2c3d",
        "icao:~~a1b2c", "cv:" + uuid.uppercased(), "cv:not-a-uuid", "record:" + recordHash.uppercased(), "record:abc"
    ]

    @Test(arguments: SkyObjectIDTests.canonical)
    func acceptsCanonicalIDs(_ raw: String) throws {
        let id = try #require(SkyObjectID(rawValue: raw))
        #expect(id.rawValue == raw)
    }

    @Test(arguments: SkyObjectIDTests.nonCanonical)
    func rejectsNonCanonicalIDs(_ raw: String) {
        #expect(SkyObjectID(rawValue: raw) == nil)
    }

    @Test func noradIdsBeyondFiveDigits() throws {
        let id = try #require(SkyObjectID.norad(270_001))
        #expect(id.rawValue == "norad:270001")
        #expect(SkyObjectID.norad(0) == nil)
    }

    @Test func uuidConstructorsLowercase() throws {
        let uuid = try #require(UUID(uuidString: "6F1C2C4E-8A7B-4D3E-9F10-2B3C4D5E6F70"))
        #expect(SkyObjectID.cv(uuid).rawValue == "cv:6f1c2c4e-8a7b-4d3e-9f10-2b3c4d5e6f70")
        #expect(SkyObjectID(rawValue: SkyObjectID.sighting(uuid).rawValue) == SkyObjectID.sighting(uuid))
    }

    @Test func encodesAsPlainString() throws {
        let ids = [try #require(SkyObjectID.hip(11767)), try #require(SkyObjectID(rawValue: "icao:~a1b2c3"))]
        let data = try JSONEncoder().encode(ids)
        #expect(String(bytes: data, encoding: .utf8) == #"["hip:11767","icao:~a1b2c3"]"#)
        #expect(try JSONDecoder().decode([SkyObjectID].self, from: data) == ids)
    }

    @Test func decodingRejectsNonCanonical() {
        let data = Data(#"["hip:011767"]"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode([SkyObjectID].self, from: data) }
    }
}

@Suite("Provenance and identification")
struct ProvenanceTests {
    static func evidence(_ method: Provenance.Method) throws -> Provenance {
        Provenance(subject: try #require(SkyObjectID.norad(25544)), method: method, source: "test",
                   dataTimestamp: nil, confidence: 0.5, rationale: "test")
    }

    @Test func aiReasoningNeverCountsTowardConfidence() throws {
        for method in Provenance.Method.allCases {
            #expect(try Self.evidence(method).countsTowardConfidence == (method != .aiReasoning))
        }
    }

    @Test func calibrationIsExplicit() throws {
        var p = try Self.evidence(.orbitPropagation)
        #expect(!p.isCalibrated)
        p.calibration = "p3d-sgp4-age-v1"
        #expect(p.isCalibrated)
    }

    @Test func identificationRoundTripsThroughJSON() throws {
        let iss = try #require(SkyObjectID.norad(25544))
        let track = SkyObjectID.cv(UUID())
        let ident = Identification(
            id: iss, kind: .spaceStation, label: "ISS (ZARYA)", status: .matched,
            position: Horizontal(azimuth: SkyAngle(degrees: 200), altitude: SkyAngle(degrees: 45), refracted: true),
            epoch: Date(timeIntervalSince1970: 1_800_000_000), positionalUncertainty: SkyAngle(degrees: 0.5),
            angularVelocity: AngularVelocity(azimuthalRadiansPerSecond: 0.01, altitudeRadiansPerSecond: -0.002),
            confidence: 0.97, evidence: [try Self.evidence(.orbitPropagation)],
            alternatives: [.init(id: try #require(SkyObjectID.norad(48274)), kind: .rocketBody, label: "CZ-5B R/B",
                                 confidence: 0.02)],
            trackID: track)
        let decoded = try JSONDecoder().decode(Identification.self, from: JSONEncoder().encode(ident))
        #expect(decoded == ident)
        #expect(!decoded.isUnidentified)
    }
}

@Suite("Latest-value box")
struct LatestValueTests {
    @Test func startsEmptyThenReturnsNewest() {
        let box = LatestValue<Int>()
        #expect(box.value == nil)
        #expect(box.read().generation == 0)
        box.publish(1)
        box.publish(2)
        #expect(box.value == 2)
        #expect(box.read().generation == 2)
    }

    @Test func initialValueCountsAsAPublish() {
        let box = LatestValue("first")
        #expect(box.read().value == "first")
        #expect(box.read().generation == 1)
    }

    @Test func concurrentPublishersAndReadersSeeAConsistentCount() async {
        let box = LatestValue<Int>()
        await withTaskGroup(of: Void.self) { group in
            for writer in 0..<8 {
                group.addTask {
                    for i in 0..<1_000 { box.publish(writer * 1_000 + i) }
                }
            }
            for _ in 0..<8 {
                group.addTask {
                    for _ in 0..<1_000 { _ = box.read() }
                }
            }
        }
        #expect(box.read().generation == 8_000)
    }

    @Test func snapshotUsability() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let observer = Observer(latitude: SkyAngle(degrees: 51.4769), longitude: SkyAngle(degrees: -0.0005),
                                heightMeters: 46, horizontalAccuracyMeters: 5)
        let snapshot = CandidateSnapshot(source: "test", observer: observer, epoch: t0,
                                         validUntil: t0.addingTimeInterval(2), candidates: [])
        #expect(snapshot.isUsable(at: t0.addingTimeInterval(2)))
        #expect(!snapshot.isUsable(at: t0.addingTimeInterval(2.001)))
    }
}
