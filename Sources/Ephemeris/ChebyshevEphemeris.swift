import Foundation
import StarnapCore

/// Why the ephemeris could not answer.
public enum EphemerisError: Error, Hashable, Sendable {
    /// The file is not a valid "starnap-chebyshev-ephemeris" version 1 file.
    case malformedData(String)
    /// The bundled resource is missing from the module bundle.
    case resourceMissing
    /// The requested TDB Julian date is outside the file's span.
    case outOfRange(julianDateTDB: Double, coverage: ClosedRange<Double>)
}

/// JSON header of a file written by `Tools/ephemeris-builder/build_ephemeris.py` (ADR 0010).
public struct ChebyshevEphemerisHeader: Codable, Hashable, Sendable {
    public struct Body: Codable, Hashable, Sendable {
        public var name: String
        /// "ssb" (solar-system barycenter) or "earth" (the geocentric Moon).
        public var center: String
        public var intervalDays: Double
        public var degree: Int
        public var intervals: Int
    }

    public var format: String
    public var version: Int
    /// Source SPK file name and SHA-256, e.g. "de421.bsp".
    public var source: String
    public var sourceSHA256: String
    public var generator: String
    public var timeScale: String
    public var frame: String
    public var unit: String
    public var startJD: Double
    public var endJD: Double
    public var earthMoonMassRatio: Double
    public var maxFitErrorKm: [String: Double]
    public var bodies: [Body]
}

/// Sun, Moon and planets from the compact Chebyshev ephemeris (ADR 0010, docs/COORDINATES.md §6).
/// Immutable and `Sendable`; load it once (≈ 2.7 MB) and share it.
public struct ChebyshevEphemeris: EphemerisProvider {
    public let header: ChebyshevEphemerisHeader
    private let coefficients: [Double]
    private let segments: [String: Segment]

    struct Segment: Hashable, Sendable {
        let offset: Int
        let intervalDays: Double
        let degree: Int
        let count: Int
    }

    static let requiredBodies = ["emb", "moon", "sun", "mercury", "venus", "mars", "jupiter", "saturn", "uranus", "neptune"]

    /// Parses a file in the builder's format. Throws `EphemerisError.malformedData` on any mismatch.
    public init(data: Data) throws {
        let parsed = try data.withUnsafeBytes { raw in try Self.parse(raw) }
        header = parsed.header
        coefficients = parsed.coefficients
        var table: [String: Segment] = [:]
        var offset = 0
        for body in header.bodies {
            table[body.name] = Segment(offset: offset, intervalDays: body.intervalDays, degree: body.degree,
                                       count: body.intervals)
            offset += body.intervals * 3 * (body.degree + 1)
        }
        segments = table
    }

    /// The file shipped in this module's bundle (`Resources/ephemeris.bin`).
    public static func bundled() throws -> ChebyshevEphemeris {
        guard let url = bundledURL else { throw EphemerisError.resourceMissing }
        return try ChebyshevEphemeris(data: Data(contentsOf: url))
    }

    /// Location of `Resources/ephemeris.bin` in this module's bundle.
    static var bundledURL: URL? { Bundle.module.url(forResource: "ephemeris", withExtension: "bin") }

    /// TDB Julian dates the file covers.
    public var coverage: ClosedRange<Double> { header.startJD...header.endJD }

    private static func parse(_ raw: UnsafeRawBufferPointer) throws -> (header: ChebyshevEphemerisHeader,
                                                                         coefficients: [Double]) {
        guard raw.count >= 12, Array(raw[0..<8]) == Array("SNEPH001".utf8) else {
            throw EphemerisError.malformedData("missing SNEPH001 magic")
        }
        let headerLength = Int(UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 8, as: UInt32.self)))
        guard 12 + headerLength <= raw.count else { throw EphemerisError.malformedData("truncated header") }
        let header = try JSONDecoder().decode(ChebyshevEphemerisHeader.self, from: Data(raw[12..<(12 + headerLength)]))
        guard header.format == "starnap-chebyshev-ephemeris", header.version == 1, header.unit == "km",
              header.timeScale == "TDB", header.endJD > header.startJD,
              Set(requiredBodies).isSubset(of: header.bodies.map(\.name)),
              header.bodies.allSatisfy({ $0.intervals > 0 && $0.degree >= 1 && $0.intervalDays > 0 }) else {
            throw EphemerisError.malformedData("unsupported header")
        }
        let start = (12 + headerLength + 7) / 8 * 8
        let count = header.bodies.reduce(0) { $0 + $1.intervals * 3 * ($1.degree + 1) }
        guard start + count * 8 == raw.count else { throw EphemerisError.malformedData("coefficient count mismatch") }
        var values = [Double](repeating: 0, count: count)
        values.withUnsafeMutableBytes { $0.copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[start...])) }
        #if _endian(big)
        values = values.map { Double(bitPattern: UInt64(littleEndian: $0.bitPattern)) }
        #endif
        return (header, values)
    }
}

// MARK: - Vectors

extension ChebyshevEphemeris {
    /// Barycentric ICRF position (km) and velocity (km/s) of a body at a TDB Julian date.
    /// Jupiter … Neptune are their system barycenters.
    public func barycentricState(of body: SolarSystemBody,
                                 julianDateTDB jd: Double) throws -> (positionKm: Vector3, velocityKmPerSecond: Vector3) {
        guard body == .moon else { return try evaluate(body.rawValue, julianDateTDB: jd) }
        let emb = try evaluate("emb", julianDateTDB: jd)
        let moon = try evaluate("moon", julianDateTDB: jd)
        let share = header.earthMoonMassRatio / (1 + header.earthMoonMassRatio)
        return (emb.positionKm + moon.positionKm * share, emb.velocityKmPerSecond + moon.velocityKmPerSecond * share)
    }

    /// Barycentric ICRF position (km) and velocity (km/s) of the Earth's centre.
    public func earthBarycentricState(julianDateTDB jd: Double) throws -> (positionKm: Vector3, velocityKmPerSecond: Vector3) {
        let emb = try evaluate("emb", julianDateTDB: jd)
        let moon = try evaluate("moon", julianDateTDB: jd)
        let share = -1 / (1 + header.earthMoonMassRatio)
        return (emb.positionKm + moon.positionKm * share, emb.velocityKmPerSecond + moon.velocityKmPerSecond * share)
    }

    /// Geocentric Moon, km and km/s.
    public func geocentricMoon(julianDateTDB jd: Double) throws -> (positionKm: Vector3, velocityKmPerSecond: Vector3) {
        try evaluate("moon", julianDateTDB: jd)
    }

    private func evaluate(_ name: String, julianDateTDB jd: Double) throws -> (positionKm: Vector3, velocityKmPerSecond: Vector3) {
        guard coverage.contains(jd), let segment = segments[name] else {
            throw EphemerisError.outOfRange(julianDateTDB: jd, coverage: coverage)
        }
        let span = segment.intervalDays
        let index = min(max(Int(((jd - header.startJD) / span).rounded(.down)), 0), segment.count - 1)
        let x = 2 * (jd - (header.startJD + Double(index) * span)) / span - 1
        let n = segment.degree + 1
        let base = segment.offset + index * 3 * n
        let px = Self.chebyshev(coefficients, base, n, x)
        let py = Self.chebyshev(coefficients, base + n, n, x)
        let pz = Self.chebyshev(coefficients, base + 2 * n, n, x)
        let perSecond = 2 / span / AstroConstants.secondsPerDay
        return (Vector3(px.value, py.value, pz.value), Vector3(px.derivative, py.derivative, pz.derivative) * perSecond)
    }

    /// Σ c_k T_k(x) and its x-derivative Σ c_k k U_{k−1}(x).
    static func chebyshev(_ c: [Double], _ base: Int, _ n: Int, _ x: Double) -> (value: Double, derivative: Double) {
        guard n > 1 else { return (c[base], 0) }
        var value = c[base] + c[base + 1] * x
        var derivative = c[base + 1]
        var tPrevious = 1.0, tCurrent = x, uPrevious = 1.0, uCurrent = 2 * x
        for k in 2..<n {
            let tNext = 2 * x * tCurrent - tPrevious
            value += c[base + k] * tNext
            derivative += c[base + k] * Double(k) * uCurrent
            let uNext = 2 * x * uCurrent - uPrevious
            tPrevious = tCurrent
            tCurrent = tNext
            uPrevious = uCurrent
            uCurrent = uNext
        }
        return (value, derivative)
    }
}

// MARK: - Apparent places

extension ChebyshevEphemeris {
    public func position(of body: SolarSystemBody, for observer: Observer, at time: AstroTime,
                         atmosphere: Atmosphere?) throws -> BodyPosition {
        let s = try state(of: body, frame: TopocentricFrame(observer: observer, time: time), atmosphere: atmosphere)
        return BodyPosition(body: body, horizontal: s.horizontal, distanceMeters: s.rangeMeters ?? 0)
    }

    /// Topocentric apparent place and motion: light time, aberration, Earth orientation, refraction
    /// (no light deflection, §6). Time argument TDB ≈ TT.
    public func state(of body: SolarSystemBody, frame: TopocentricFrame, atmosphere: Atmosphere?) throws -> TopocentricState {
        let c = AstroConstants.speedOfLightKmPerSecond
        let jd = frame.time.jdTT
        let earth = try earthBarycentricState(julianDateTDB: jd)
        let observerPosition = earth.positionKm + frame.observerGCRSKm
        let observerVelocity = earth.velocityKmPerSecond + frame.observerGCRSVelocityKmPerSecond
        var target = try barycentricState(of: body, julianDateTDB: jd)
        var r = target.positionKm - observerPosition
        for _ in 0..<3 {
            target = try barycentricState(of: body, julianDateTDB: jd - r.length / c / AstroConstants.secondsPerDay)
            r = target.positionKm - observerPosition
        }
        let distance = r.length
        let beta = observerVelocity * (1 / c)
        let direction = Motion.aberrate(r * (1 / distance), beta: beta, inverseGamma: (1 - beta.dot(beta)).squareRoot())
        let positionENU = frame.gcrsToENU * direction * distance
        let velocityENU = frame.gcrsToENU * (target.velocityKmPerSecond - observerVelocity)
            - frame.local.rotationENU.cross(positionENU)
        return Motion.state(positionENU: positionENU * 1000, velocityENU: velocityENU * 1000, atmosphere: atmosphere,
                            refractionScale: 1, hasRange: true)
    }
}
