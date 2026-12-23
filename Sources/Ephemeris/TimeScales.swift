import Foundation
import StarnapCore

// UTC → TT, UT1 and ΔT (docs/COORDINATES.md §2).

/// Why a time-scale conversion failed.
public enum TimeScaleError: Error, Hashable, Sendable {
    /// The date is outside 1800-01-01 … 2200-01-01 UTC, where no model is maintained.
    case outsideSupportedRange(julianDateUTC: Double)
    /// A UT1 table that is empty, unsorted, or starts before 1972 (no TAI − UTC there).
    case invalidUT1Table(String)
}

/// TAI − UTC steps (IERS Bulletin C / `Leap_Second.dat`), with the date the data stops being
/// guaranteed. Entries are sorted by `mjd`; each applies from 00:00 UTC of that day.
public struct LeapSecondTable: Hashable, Sendable {
    public struct Entry: Hashable, Sendable, Codable {
        /// Modified Julian Date (UTC) from which `taiMinusUTC` applies.
        public var mjd: Int
        /// TAI − UTC in seconds.
        public var taiMinusUTC: Double

        public init(mjd: Int, taiMinusUTC: Double) {
            self.mjd = mjd
            self.taiMinusUTC = taiMinusUTC
        }
    }

    public let entries: [Entry]
    /// "File expires on" date of the source file: no leap second can be announced later than this
    /// without a newer file existing.
    public let expires: Date
    /// Provenance of the values.
    public let source: String

    public init(entries: [Entry], expires: Date, source: String) {
        self.entries = entries.sorted { $0.mjd < $1.mjd }
        self.expires = expires
        self.source = source
    }

    /// TAI − UTC (s) at a UTC Julian date; nil before the first entry (1972-01-01).
    /// After the last entry the last value applies (also after `expires`; see §2).
    public func taiMinusUTC(atJulianDateUTC jd: Double) -> Double? {
        let mjd = jd - AstroConstants.mjdOffset
        guard let first = entries.first, mjd >= Double(first.mjd) else { return nil }
        var value = first.taiMinusUTC
        for entry in entries where Double(entry.mjd) <= mjd {
            value = entry.taiMinusUTC
        }
        return value
    }

    /// True when `date` is within `margin` seconds of the expiry date, or past it.
    public func isStale(at date: Date, margin: TimeInterval = 0) -> Bool {
        date.addingTimeInterval(margin) >= expires
    }
}

extension LeapSecondTable {
    /// IERS `Leap_Second.dat` "updated through IERS Bulletin 72 issued in July 2026",
    /// "File expires on 28 June 2027" (SHA-256 6cb6f5d4…268d7, from astropy-iers-data 0.2026.12.7).
    public static let bundled = LeapSecondTable(
        entries: [
            (41_317, 10), (41_499, 11), (41_683, 12), (42_048, 13), (42_413, 14), (42_778, 15), (43_144, 16),
            (43_509, 17), (43_874, 18), (44_239, 19), (44_786, 20), (45_151, 21), (45_516, 22), (46_247, 23),
            (47_161, 24), (47_892, 25), (48_257, 26), (48_804, 27), (49_169, 28), (49_534, 29), (50_083, 30),
            (50_630, 31), (51_179, 32), (53_736, 33), (54_832, 34), (56_109, 35), (57_204, 36), (57_754, 37)
        ].map { Entry(mjd: $0.0, taiMinusUTC: Double($0.1)) },
        expires: Date(timeIntervalSince1970: 1_814_140_800),  // 2027-06-28T00:00:00Z
        source: "IERS Leap_Second.dat, Bulletin C 72 (July 2026), expires 2027-06-28")
}

/// Daily UT1 − UTC values (IERS Bulletin A / finals2000A, measured and predicted), interpolated
/// linearly in UT1 − TAI so that leap seconds never smear into a day of wrong values.
public struct UT1Table: Hashable, Sendable {
    public struct Row: Hashable, Sendable, Codable {
        /// Modified Julian Date (UTC midnight).
        public var mjd: Int
        /// UT1 − UTC in seconds at that midnight.
        public var ut1MinusUTC: Double

        public init(mjd: Int, ut1MinusUTC: Double) {
            self.mjd = mjd
            self.ut1MinusUTC = ut1MinusUTC
        }
    }

    public let rows: [Row]
    public let leapSeconds: LeapSecondTable
    private let mjds: [Double]
    private let ut1MinusTAI: [Double]

    /// Throws `TimeScaleError.invalidUT1Table` for fewer than two rows, repeated days, or rows
    /// before 1972 (where TAI − UTC is undefined). Missing days are interpolated across, up to
    /// `maximumGapDays`; inside a longer gap there is no value and the caller's fallback applies.
    public init(rows: [Row], leapSeconds: LeapSecondTable = .bundled) throws {
        let sorted = rows.sorted { $0.mjd < $1.mjd }
        guard sorted.count >= 2 else { throw TimeScaleError.invalidUT1Table("needs at least two rows") }
        guard zip(sorted, sorted.dropFirst()).allSatisfy({ $0.mjd < $1.mjd }) else {
            throw TimeScaleError.invalidUT1Table("repeated MJD")
        }
        var offsets: [Double] = []
        for row in sorted {
            guard let taiMinusUTC = leapSeconds.taiMinusUTC(atJulianDateUTC: Double(row.mjd) + AstroConstants.mjdOffset) else {
                throw TimeScaleError.invalidUT1Table("MJD \(row.mjd) is before the leap-second table")
            }
            offsets.append(row.ut1MinusUTC - taiMinusUTC)
        }
        self.rows = sorted
        self.leapSeconds = leapSeconds
        self.mjds = sorted.map { Double($0.mjd) }
        self.ut1MinusTAI = offsets
    }

    /// Longest span between two rows that is interpolated (UT1 − UTC changes ≤ 3 ms per day).
    public static let maximumGapDays = 7.0

    /// First and last covered MJD.
    public var coverage: ClosedRange<Int> { rows[0].mjd...rows[rows.count - 1].mjd }

    /// UT1 − UTC (s) at a UTC Julian date, or nil outside the table or inside a gap longer than
    /// `maximumGapDays`.
    public func ut1MinusUTC(atJulianDateUTC jd: Double) -> Double? {
        let mjd = jd - AstroConstants.mjdOffset
        guard mjd >= mjds[0], mjd <= mjds[mjds.count - 1],
              let taiMinusUTC = leapSeconds.taiMinusUTC(atJulianDateUTC: jd) else { return nil }
        var low = 0, high = mjds.count - 1
        while high - low > 1 {
            let mid = (low + high) / 2
            if mjds[mid] <= mjd { low = mid } else { high = mid }
        }
        guard mjds[high] - mjds[low] <= Self.maximumGapDays else { return nil }
        let fraction = (mjd - mjds[low]) / (mjds[high] - mjds[low])
        let interpolated = ut1MinusTAI[low] + fraction * (ut1MinusTAI[high] - ut1MinusTAI[low])
        return interpolated + taiMinusUTC
    }
}

/// UTC → `AstroTime` with the policy of docs/COORDINATES.md §2: leap-second table and optional
/// UT1 table from 1972, Espenak & Meeus ΔT for 1800–1971, an error outside 1800–2200.
public struct StandardTimeScales: TimeScaleProvider {
    public var leapSeconds: LeapSecondTable
    /// Daily UT1 − UTC from the backend. nil, or a date outside it, means UT1 = UTC (bound 0.9 s).
    public var ut1: UT1Table?

    /// 1800-01-01T00:00:00Z and 2200-01-01T00:00:00Z as UTC Julian dates.
    public static let supportedJulianDates = 2_378_496.5..<2_524_593.5

    public init(leapSeconds: LeapSecondTable = .bundled, ut1: UT1Table? = nil) {
        self.leapSeconds = leapSeconds
        self.ut1 = ut1
    }

    public func astroTime(for date: Date) throws -> AstroTime {
        try astroTime(julianDateUTC: AstroTime.julianDate(date))
    }

    /// Same as `astroTime(for:)` for a UTC Julian date.
    public func astroTime(julianDateUTC jd: Double) throws -> AstroTime {
        guard jd.isFinite, Self.supportedJulianDates.contains(jd) else {
            throw TimeScaleError.outsideSupportedRange(julianDateUTC: jd)
        }
        if let taiMinusUTC = leapSeconds.taiMinusUTC(atJulianDateUTC: jd) {
            let ut1MinusUTC = ut1?.ut1MinusUTC(atJulianDateUTC: jd) ?? 0
            return AstroTime(jdUTC: jd, ttMinusUTC: AstroConstants.ttMinusTAI + taiMinusUTC, ut1MinusUTC: ut1MinusUTC)
        }
        let year = 2000 + (jd - AstroConstants.j2000) / AstroConstants.daysPerJulianYear
        return AstroTime(jdUTC: jd, ttMinusUTC: DeltaT.espenakMeeus(decimalYear: year), ut1MinusUTC: 0)
    }
}

extension AstroTime {
    /// The instant `seconds` later on the UTC clock, keeping TT − UTC and UT1 − UTC: exact until the
    /// next leap second, and UT1 drifts ≤ 3 ms per day. For stepping frames at display rate.
    public func advanced(by seconds: Double) -> AstroTime {
        AstroTime(jdUTC: jdUTC + seconds / AstroConstants.secondsPerDay, ttMinusUTC: ttMinusUTC, ut1MinusUTC: ut1MinusUTC)
    }
}

/// ΔT = TT − UT1 before 1972, where no leap-second or IERS data exist.
enum DeltaT {
    /// Espenak & Meeus (2006) polynomials (NASA eclipse site), seconds; valid 1800–1986.
    static func espenakMeeus(decimalYear y: Double) -> Double {
        let horner = EarthOrientation.horner
        switch y {
        case ..<1860:
            return horner(y - 1800, [13.72, -0.332447, 0.0068612, 0.0041116, -0.00037436, 0.0000121272,
                                     -0.0000001699, 0.000000000875])
        case ..<1900:
            return horner(y - 1860, [7.62, 0.5737, -0.251754, 0.01680668, -0.0004473624, 1 / 233_174.0])
        case ..<1920:
            return horner(y - 1900, [-2.79, 1.494119, -0.0598939, 0.0061966, -0.000197])
        case ..<1941:
            return horner(y - 1920, [21.20, 0.84493, -0.076100, 0.0020936])
        case ..<1961:
            return horner(y - 1950, [29.07, 0.407, -1 / 233.0, 1 / 2547.0])
        default:
            return horner(y - 1975, [45.45, 1.067, -1 / 260.0, -1 / 718.0])
        }
    }
}
