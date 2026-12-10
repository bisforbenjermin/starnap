import Foundation
import StarnapCore

// Owner prompt: P4c (MAX effort). Formats here become PERMANENT once anchored on a public chain,
// so this file is a guarded path: cheap-model runners must escalate instead of changing it.
// See docs/VERIFICATION.md.
//
// Threading: records are built and appended to the local log by a dedicated actor, off the frame
// path, when the user logs or flags something. Hashing and encoding are pure and synchronous.

/// What was seen, by whom (pseudonymous key), when, from where (privacy-coarsened), and why.
public struct SightingRecord: Hashable, Sendable, Codable {
    public var schemaVersion: Int
    public var recordID: UUID
    public var observedAt: Date
    /// Public key (or its fingerprint) of the device-held signing key. Pseudonymous, not an account id.
    public var reporterKey: String
    /// Coarsened location; the precise one is only committed to (see `locationCommitment`).
    public var coarseLocation: Observer
    /// Hash commitment to the precise location, so it can be revealed later to prove priority.
    public var locationCommitment: String
    public var pointing: Horizontal
    public var pointingUncertainty: SkyAngle
    public var identification: Identification
    /// Versions of catalogs, models and app build used, so a third party can re-run the decision.
    public var environment: [String: String]

    public init(schemaVersion: Int, recordID: UUID, observedAt: Date, reporterKey: String,
                coarseLocation: Observer, locationCommitment: String, pointing: Horizontal,
                pointingUncertainty: SkyAngle, identification: Identification, environment: [String: String]) {
        self.schemaVersion = schemaVersion
        self.recordID = recordID
        self.observedAt = observedAt
        self.reporterKey = reporterKey
        self.coarseLocation = coarseLocation
        self.locationCommitment = locationCommitment
        self.pointing = pointing
        self.pointingUncertainty = pointingUncertainty
        self.identification = identification
        self.environment = environment
    }
}

/// Deterministic bytes for hashing. PROVISIONAL: sorted-key JSON is not a full canonical form
/// (float formatting, Unicode normalization). P4c must pick and freeze one (e.g. RFC 8785 JCS or
/// deterministic CBOR) and ship cross-language test vectors.
public enum CanonicalEncoding {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(value)
    }
}

/// SHA-256 abstraction so this module stays Linux-buildable. P4c wires CryptoKit / swift-crypto.
public protocol Digest256: Sendable {
    func sha256(_ data: Data) -> Data
}

/// One link in the append-only, hash-chained local log.
public struct LedgerEntry: Hashable, Sendable, Codable {
    public var index: UInt64
    public var previousHash: String     // hex; all-zero for genesis
    public var recordHash: String       // hex SHA-256 of canonical record bytes
    public var entryHash: String        // hex SHA-256(previousHash || recordHash || index)
    public var signature: String?       // device key signature over entryHash

    public init(index: UInt64, previousHash: String, recordHash: String, entryHash: String, signature: String?) {
        self.index = index
        self.previousHash = previousHash
        self.recordHash = recordHash
        self.entryHash = entryHash
        self.signature = signature
    }
}

/// Proof that a hash existed at a time, from an external anchor (OpenTimestamps → Bitcoin, etc.).
public struct AnchorProof: Hashable, Sendable, Codable {
    public var scheme: String           // "opentimestamps"
    public var anchoredHash: String     // usually a Merkle root over a batch of entryHashes
    public var proof: Data
    public var status: Status
    public enum Status: String, Sendable, Codable { case pending, confirmed, failed }

    public init(scheme: String, anchoredHash: String, proof: Data, status: Status) {
        self.scheme = scheme
        self.anchoredHash = anchoredHash
        self.proof = proof
        self.status = status
    }
}

public protocol Anchor: Sendable {
    var scheme: String { get }
    func submit(hash: Data) async throws -> AnchorProof
    func upgrade(_ proof: AnchorProof) async throws -> AnchorProof
}
