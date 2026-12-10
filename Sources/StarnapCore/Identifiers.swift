import Foundation

/// Stable, namespaced identity of a thing in the sky (or of a record about one).
///
/// Written as `"<namespace>:<value>"`, e.g. `hip:11767`, `norad:25544`, `icao:a1b2c3`.
/// Encodes to JSON as that single string. Values are validated on construction, so two ids that
/// refer to the same object always compare equal (no leading zeros, fixed letter case).
/// The namespace table and the rationale are in docs/ARCHITECTURE.md ("Object ids") and ADR 0005.
public struct SkyObjectID: Hashable, Comparable, Sendable, CustomStringConvertible {
    public enum Namespace: String, Hashable, Sendable, CaseIterable, Codable {
        /// Hipparcos catalog number, decimal, 1...999999, no leading zeros. `hip:11767` (Polaris).
        case hip
        /// Solar-system body, lowercase English name: sun, moon, mercury ... neptune. `body:jupiter`.
        case body
        /// Deep-sky object, lowercase catalog prefix + number: `dso:m31`, `dso:ngc224`, `dso:ic434`.
        /// One canonical id per object is chosen by the catalog build (P1c); others are search aliases.
        case dso
        /// Constellation, IAU three-letter abbreviation with IAU capitalization: `con:UMa`, `con:TrA`.
        case con
        /// Satellite catalog number, decimal, no leading zeros, may exceed 99999 (CelesTrak ran out of
        /// 5-digit numbers in July 2026). Alpha-5 TLE ids are converted to decimal at ingest. `norad:25544`.
        case norad
        /// 24-bit ICAO aircraft address, 6 lowercase hex digits. A leading `~` marks a non-ICAO
        /// (TIS-B / anonymous) address as aggregators report it. `icao:a1b2c3`, `icao:~a1b2c3`.
        case icao
        /// A camera track (detections linked across frames by P4b), lowercase UUID.
        case cv
        /// A community sighting cluster assigned by the backend (P4d), lowercase UUID.
        case sighting
        /// One signed sighting record: 64 lowercase hex digits of its record hash (P4c defines the hash).
        case record
    }

    public let namespace: Namespace
    public let value: String

    /// Validating initializer. Returns nil when `value` is not canonical for `namespace`.
    public init?(_ namespace: Namespace, _ value: String) {
        guard Self.isCanonical(value, in: namespace) else { return nil }
        self.namespace = namespace
        self.value = value
    }

    /// Parses `"<namespace>:<value>"`. Returns nil for unknown namespaces or non-canonical values.
    public init?(rawValue: String) {
        guard let colon = rawValue.firstIndex(of: ":"),
              let namespace = Namespace(rawValue: String(rawValue[..<colon])) else { return nil }
        self.init(namespace, String(rawValue[rawValue.index(after: colon)...]))
    }

    public var rawValue: String { "\(namespace.rawValue):\(value)" }
    public var description: String { rawValue }

    public static func < (lhs: SkyObjectID, rhs: SkyObjectID) -> Bool { lhs.rawValue < rhs.rawValue }

    // MARK: - Convenience constructors for the common, always-valid cases

    public static func hip(_ number: Int) -> SkyObjectID? { SkyObjectID(.hip, String(number)) }
    public static func norad(_ number: Int) -> SkyObjectID? { SkyObjectID(.norad, String(number)) }
    public static func cv(_ track: UUID) -> SkyObjectID {
        // A lowercased UUID string is always canonical for `.cv`.
        SkyObjectID(unchecked: .cv, track.uuidString.lowercased())
    }
    public static func sighting(_ cluster: UUID) -> SkyObjectID {
        SkyObjectID(unchecked: .sighting, cluster.uuidString.lowercased())
    }

    private init(unchecked namespace: Namespace, _ value: String) {
        self.namespace = namespace
        self.value = value
    }
}

extension SkyObjectID: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let id = SkyObjectID(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a canonical SkyObjectID: \(raw)")
        }
        self = id
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

// MARK: - Validation

extension SkyObjectID {
    static func isCanonical(_ value: String, in namespace: Namespace) -> Bool {
        switch namespace {
        case .hip: return isDecimal(value, maxDigits: 6)
        case .norad: return isDecimal(value, maxDigits: 9)
        case .body: return value.count <= 16 && !value.isEmpty && value.allSatisfy { ("a"..."z").contains($0) }
        case .dso: return isDeepSky(value)
        case .con: return isConstellation(value)
        case .icao: return isICAO(value)
        case .cv, .sighting: return isLowercaseUUID(value)
        case .record: return value.count == 64 && value.allSatisfy(isLowerHex)
        }
    }

    private static func isDecimal(_ value: String, maxDigits: Int) -> Bool {
        guard let first = value.first, first != "0", value.count <= maxDigits else { return false }
        return value.allSatisfy { ("0"..."9").contains($0) }
    }

    private static func isDeepSky(_ value: String) -> Bool {
        for prefix in ["ngc", "ic", "m"] where value.hasPrefix(prefix) {
            return isDecimal(String(value.dropFirst(prefix.count)), maxDigits: 5)
        }
        return false
    }

    private static func isConstellation(_ value: String) -> Bool {
        let chars = Array(value)
        guard chars.count == 3, chars[0].isASCII, chars[0].isUppercase else { return false }
        return chars.dropFirst().allSatisfy { $0.isASCII && $0.isLetter }
    }

    private static func isICAO(_ value: String) -> Bool {
        let hex = value.hasPrefix("~") ? String(value.dropFirst()) : value
        return hex.count == 6 && hex.allSatisfy(isLowerHex)
    }

    private static func isLowercaseUUID(_ value: String) -> Bool {
        value.count == 36 && value == value.lowercased() && UUID(uuidString: value) != nil
    }

    private static func isLowerHex(_ char: Character) -> Bool {
        ("0"..."9").contains(char) || ("a"..."f").contains(char)
    }
}
