import Foundation
import StarnapCore

/// Why a star bundle could not be used. The app shows "Star catalogue unavailable" for all of these.
public enum StarCatalogError: Error, Equatable, Sendable {
    case unavailable(String)
    case unsupportedVersion(UInt32)
    case corrupt(String)
}

/// Star catalog backed by the bundle that Tools/catalog-builder writes (docs/CATALOG_FORMAT.md).
/// Everything is decoded at load, so queries only compare and copy.
public struct BinaryStarCatalog: StarCatalog {
    public let name: String
    /// SPDX id or `LicenseRef-...` of the data, for `Provenance.license`.
    public let license: String
    public let epochJulianYear: Double
    /// Invented stars, for tests only. Never show these to a user as real.
    public let isSynthetic: Bool
    /// The data may not be used commercially.
    public let isNonCommercial: Bool
    public var count: Int { records.count }

    let records: [StarRecord]
    private let directions: [Vector3]
    private let zones: [Int]
    private let cells: [Int]
    private let namesToIndex: [String: Int]

    /// Reads and decodes a bundle. Call at app start, never on the frame path.
    public static func load(contentsOf url: URL) async throws -> BinaryStarCatalog {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw StarCatalogError.unavailable(url.lastPathComponent)
        }
        return try BinaryStarCatalog(data: data)
    }

    public init(data: Data) throws {
        let reader = ByteReader(data)
        let header = try Header(reader)
        name = try reader.string(at: header.nameOffset, in: header.strings)
        license = try reader.string(at: header.licenseOffset, in: header.strings)
        epochJulianYear = header.epoch
        isSynthetic = header.flags & 1 != 0
        isNonCommercial = header.flags & 2 != 0
        zones = try reader.table(at: Header.size, count: header.zoneCount + 1, last: header.cellCount)
        cells = try reader.table(at: header.cellsOffset, count: header.cellCount + 1, last: header.starCount)

        var records: [StarRecord] = []
        var directions: [Vector3] = []
        var names: [String: Int] = [:]
        records.reserveCapacity(header.starCount)
        directions.reserveCapacity(header.starCount)
        for index in 0..<header.starCount {
            let record = try Self.record(reader, at: header.starsOffset + index * Header.starSize, header)
            directions.append(Self.direction(record.astrometry.position))
            // A second alias can resolve to this same record during indexing.
            records.append(record)
            for key in [record.properName, record.bayer, record.id.rawValue] {
                guard let key = key?.lowercased() else { continue }
                // Components of a multiple star can share a designation: keep the brightest.
                if let other = names[key], records[other].magnitude <= record.magnitude { continue }
                names[key] = index
            }
        }
        self.records = records
        self.directions = directions
        namesToIndex = names
        try checkIndex()
    }

    public func stars(near center: Equatorial, radius: SkyAngle, magnitudeLimit: Double) -> [StarRecord] {
        // Validate before converting coordinates to integer cell bounds.
        guard center.rightAscension.radians.isFinite,
              abs(center.declination.radians) <= Double.pi / 2,
              radius.radians >= 0, !magnitudeLimit.isNaN else { return [] }
        // Chord length stays precise for tiny radii, where a cosine would not.
        let chord = 2 * sin(min(radius.radians, .pi) / 2)
        let limit = chord * chord + 1e-15
        let target = Self.direction(center)
        var found: [StarRecord] = []
        forEachCell(near: center, radius: radius.degrees) { cell in
            for index in cells[cell]..<cells[cell + 1] {
                // Cells are sorted brightest first.
                if records[index].magnitude >= magnitudeLimit { break }
                let offset = directions[index] - target
                if offset.dot(offset) <= limit { found.append(records[index]) }
            }
        }
        return found
    }

    public func star(named query: String) -> StarRecord? {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        let key = words.joined(separator: " ")
        if let index = namesToIndex[key] { return records[index] }
        // "HIP 11767", "HIP11767" and "11767" all mean hip:11767.
        let digits = (key.hasPrefix("hip") ? String(key.dropFirst(3)) : key).trimmingCharacters(in: .whitespaces)
        return namesToIndex["hip:" + digits].map { records[$0] }
    }
}

// MARK: - Spatial index

extension BinaryStarCatalog {
    private func forEachCell(near center: Equatorial, radius: Double, _ body: (Int) -> Void) {
        let zoneCount = zones.count - 1
        let dec = center.declination.degrees
        // Padding so rounding at a cell edge can only add a cell, never miss one.
        let reach = radius + 1e-6
        let first = Self.zone(of: max(-90, dec - reach), zoneCount: zoneCount)
        let last = Self.zone(of: min(90, dec + reach), zoneCount: zoneCount)
        // Widest right-ascension half-width of the circle. A circle that touches a pole spans them all.
        var halfWidth = 180.0
        if abs(dec) + reach < 90 {
            let ratio = sin(reach * .pi / 180) / cos(dec * .pi / 180)
            halfWidth = asin(min(1, ratio)) * 180 / .pi + 1e-6
        }
        let ra = center.rightAscension.normalized.degrees
        for zone in first...last {
            let start = zones[zone], cellCount = zones[zone + 1] - start
            let width = 360 / Double(cellCount)
            let low = Int(((ra - halfWidth) / width).rounded(.down))
            let high = Int(((ra + halfWidth) / width).rounded(.down))
            if high - low + 1 >= cellCount {
                for cell in start..<(start + cellCount) { body(cell) }
            } else {
                for cell in low...high { body(start + (cell + cellCount) % cellCount) }
            }
        }
    }

    private static func zone(of declination: Double, zoneCount: Int) -> Int {
        min(zoneCount - 1, Int((declination + 90) / (180 / Double(zoneCount))))
    }

    /// Every star must sit in the cell its position implies, brightest first, or queries would miss it.
    private func checkIndex() throws {
        let zoneCount = zones.count - 1
        for zone in 0..<zoneCount {
            let cellCount = zones[zone + 1] - zones[zone]
            guard cellCount > 0 else { throw StarCatalogError.corrupt("empty zone") }
            for cell in 0..<cellCount {
                var previous = -Double.infinity
                for index in cells[zones[zone] + cell]..<cells[zones[zone] + cell + 1] {
                    let position = records[index].astrometry.position
                    let expected = position.rightAscension.degrees / 360 * Double(cellCount)
                    // Radians and back can move a star by a rounding error across a cell edge.
                    guard abs(expected - Double(cell) - 0.5) <= 0.5 + 1e-9,
                          abs((position.declination.degrees + 90) / 180 * Double(zoneCount) - Double(zone) - 0.5)
                              <= 0.5 + 1e-9,
                          records[index].magnitude >= previous
                    else { throw StarCatalogError.corrupt("star \(index) is in the wrong cell") }
                    previous = records[index].magnitude
                }
            }
        }
    }

    private static func direction(_ position: Equatorial) -> Vector3 {
        let ra = position.rightAscension.radians, dec = position.declination.radians
        return Vector3(cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec))
    }
}

// MARK: - Decoding

extension BinaryStarCatalog {
    private static func record(_ reader: ByteReader, at offset: Int, _ header: Header) throws -> StarRecord {
        let ra = reader.double(offset), dec = reader.double(offset + 8)
        guard ra >= 0, ra < 360, abs(dec) <= 90 else { throw StarCatalogError.corrupt("position out of range") }
        guard let id = SkyObjectID.hip(Int(reader.uint32(offset + 36))) else {
            throw StarCatalogError.corrupt("star id")
        }
        func hundredths(_ at: Int) -> Double? {
            let raw = reader.int32(offset + at)
            return raw == .min ? nil : Double(raw) / 100
        }
        let color = reader.int16(offset + 34)
        let properName = try reader.string(at: reader.int(offset + 40), in: header.strings)
        let bayer = try reader.string(at: reader.int(offset + 44), in: header.strings)
        return StarRecord(
            id: id,
            properName: properName.isEmpty ? nil : properName,
            bayer: bayer.isEmpty ? nil : bayer,
            astrometry: CatalogAstrometry(
                position: Equatorial(rightAscension: SkyAngle(degrees: ra), declination: SkyAngle(degrees: dec),
                                     frame: .icrs),
                epochJulianYear: header.epoch,
                properMotionRAcosDecMasPerYear: hundredths(16) ?? 0,
                properMotionDecMasPerYear: hundredths(20) ?? 0,
                parallaxMas: hundredths(24),
                radialVelocityKmPerSecond: hundredths(28)
            ),
            magnitude: Double(reader.int16(offset + 32)) / 1000,
            colorIndexBV: color == .min ? nil : Double(color) / 1000
        )
    }
}

/// The fixed 64-byte header, checked against the file's length and CRC before anything else is read.
private struct Header {
    static let size = 64
    static let starSize = 48
    let starCount: Int, zoneCount: Int, cellCount: Int
    let epoch: Double
    let nameOffset: Int, licenseOffset: Int
    let flags: UInt32
    let cellsOffset: Int, starsOffset: Int
    let strings: Range<Int>

    init(_ reader: ByteReader) throws {
        guard reader.count >= Self.size, reader.bytes[0..<8].elementsEqual("STARNAPC".utf8) else {
            throw StarCatalogError.corrupt("not a star bundle")
        }
        let version = reader.uint32(8)
        guard version == 1 else { throw StarCatalogError.unsupportedVersion(version) }
        starCount = reader.int(16)
        zoneCount = reader.int(20)
        cellCount = reader.int(24)
        let stringBytes = reader.int(28)
        epoch = reader.double(32)
        nameOffset = reader.int(40)
        licenseOffset = reader.int(44)
        flags = reader.uint32(48)
        cellsOffset = Self.size + (zoneCount + 1) * 4
        starsOffset = cellsOffset + (cellCount + 1) * 4
        let stringsOffset = starsOffset + starCount * Self.starSize
        strings = stringsOffset..<(stringsOffset + stringBytes)
        guard strings.upperBound == reader.count, stringBytes > 0, reader.bytes[reader.count - 1] == 0 else {
            throw StarCatalogError.corrupt("length does not match the header")
        }
        guard zoneCount > 0, epoch.isFinite else { throw StarCatalogError.corrupt("header") }
        guard reader.crc32(from: 16) == reader.uint32(12) else { throw StarCatalogError.corrupt("checksum") }
    }
}

/// Little-endian access to a byte array. Callers check bounds through `Header` first.
private struct ByteReader {
    let bytes: [UInt8]
    var count: Int { bytes.count }

    init(_ data: Data) { bytes = [UInt8](data) }

    func uint32(_ at: Int) -> UInt32 {
        UInt32(bytes[at]) | UInt32(bytes[at + 1]) << 8 | UInt32(bytes[at + 2]) << 16 | UInt32(bytes[at + 3]) << 24
    }
    func int(_ at: Int) -> Int { Int(uint32(at)) }
    func int32(_ at: Int) -> Int32 { Int32(bitPattern: uint32(at)) }
    func int16(_ at: Int) -> Int16 { Int16(bitPattern: UInt16(bytes[at]) | UInt16(bytes[at + 1]) << 8) }
    func double(_ at: Int) -> Double {
        Double(bitPattern: UInt64(uint32(at)) | UInt64(uint32(at + 4)) << 32)
    }

    /// `count` non-decreasing offsets that start at 0 and end at `last`.
    func table(at offset: Int, count: Int, last: Int) throws -> [Int] {
        let values = (0..<count).map { int(offset + $0 * 4) }
        guard values.first == 0, values.last == last, zip(values, values.dropFirst()).allSatisfy({ $0 <= $1 }) else {
            throw StarCatalogError.corrupt("index table")
        }
        return values
    }

    /// NUL-terminated UTF-8. Offset 0 is the empty string.
    func string(at offset: Int, in range: Range<Int>) throws -> String {
        guard offset < range.count else { throw StarCatalogError.corrupt("string offset") }
        let tail = bytes[(range.lowerBound + offset)..<range.upperBound]
        guard let text = String(bytes: tail.prefix { $0 != 0 }, encoding: .utf8) else {
            throw StarCatalogError.corrupt("string encoding")
        }
        return text
    }

    /// CRC-32 (IEEE), the same one zlib computes.
    func crc32(from start: Int) -> UInt32 {
        let table = (0..<256).map { value -> UInt32 in
            (0..<8).reduce(UInt32(value)) { crc, _ in crc & 1 == 1 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1 }
        }
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes[start...] { crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
        return ~crc
    }
}
