import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

@Suite("UTC to TT and UT1")
struct TimeScaleTests {
    static let fixture: TimeScaleFile? = try? Fixtures.load("timescales.json")

    func fixtureFile() throws -> TimeScaleFile { try #require(Self.fixture) }

    @Test func leapSecondTableMatchesReference() throws {
        let scales = StandardTimeScales()
        let modern = try fixtureFile().cases.filter { $0.scales.jdUTC >= 2_441_317.5 }  // from 1972-01-01
        #expect(modern.count == 14)
        for c in modern {
            let time = try scales.astroTime(julianDateUTC: c.scales.jdUTC)
            #expect(abs(time.ttMinusUTC - c.scales.ttMinusUTC) < 1e-9, "\(c.scales.utc)")
        }
    }

    /// Fails 60 days before the bundled IERS file expires, so CI turns red with time to refresh it:
    /// copy the new Leap_Second.dat entries and expiry into `LeapSecondTable.bundled`, then
    /// regenerate the fixtures (docs/COORDINATES.md §13).
    @Test func leapSecondTableIsNotStale() {
        let sixtyDays: TimeInterval = 60 * 86_400
        #expect(!LeapSecondTable.bundled.isStale(at: Date(), margin: sixtyDays),
                "Leap-second table expires \(LeapSecondTable.bundled.expires): refresh it from IERS Bulletin C")
    }

    @Test func bundledTableMatchesFixtureSource() throws {
        #expect(try fixtureFile().header.leapSecondFileExpires == "28 June 2027")
        #expect(LeapSecondTable.bundled.expires == ISO8601DateFormatter().date(from: "2027-06-28T00:00:00Z"))
        #expect(LeapSecondTable.bundled.entries.count == 28)
        #expect(LeapSecondTable.bundled.entries.last == LeapSecondTable.Entry(mjd: 57_754, taiMinusUTC: 37))
    }

    @Test func ut1TableMatchesReference() throws {
        let file = try fixtureFile()
        let table = try UT1Table(rows: file.ut1Table.map { UT1Table.Row(mjd: $0.mjd, ut1MinusUTC: $0.ut1MinusUTC) })
        let scales = StandardTimeScales(ut1: table)
        var checked = 0
        for c in file.cases where table.ut1MinusUTC(atJulianDateUTC: c.scales.jdUTC) != nil {
            let time = try scales.astroTime(julianDateUTC: c.scales.jdUTC)
            #expect(abs(time.ut1MinusUTC - c.scales.ut1MinusUTC) < 1e-4, "\(c.scales.utc)")
            checked += 1
        }
        #expect(checked == 6)
        // The fixture table has holes of years between its windows: no straight line across them.
        let inHole = try #require(file.cases.first { $0.scales.utc == "2015-06-30T23:59:59Z" })
        #expect(table.ut1MinusUTC(atJulianDateUTC: inHole.scales.jdUTC) == nil)
        #expect(try scales.astroTime(julianDateUTC: inHole.scales.jdUTC).ut1MinusUTC == 0)
    }

    @Test func ut1TableInterpolatesAcrossLeapSecond() throws {
        let file = try fixtureFile()
        let table = try UT1Table(rows: file.ut1Table.map { UT1Table.Row(mjd: $0.mjd, ut1MinusUTC: $0.ut1MinusUTC) })
        let scales = StandardTimeScales(ut1: table)
        let before = try #require(file.cases.first { $0.scales.utc == "2016-12-31T23:59:59Z" })
        let after = try #require(file.cases.first { $0.scales.utc == "2017-01-01T00:00:01Z" })
        let t0 = try scales.astroTime(julianDateUTC: before.scales.jdUTC)
        let t1 = try scales.astroTime(julianDateUTC: after.scales.jdUTC)
        #expect(abs(t0.ut1MinusUTC - before.scales.ut1MinusUTC) < 1e-4)
        #expect(abs(t1.ut1MinusUTC - after.scales.ut1MinusUTC) < 1e-4)
        #expect(abs(t1.ttMinusUTC - t0.ttMinusUTC - 1) < 1e-12)
        // 2 s on the POSIX clock span 3 s of real time (23:59:60 exists): UT1 advances ~3 s, no jump.
        #expect(abs((t1.jdUT1 - t0.jdUT1) * 86_400 - 3) < 1e-3)
    }

    @Test func deltaTBefore1972FollowsAPublishedModel() throws {
        let scales = StandardTimeScales()
        let historic = try fixtureFile().cases.filter { $0.scales.jdUTC < 2_441_317.5 }
        #expect(historic.count == 8)
        for c in historic {
            let time = try scales.astroTime(julianDateUTC: c.scales.jdUTC)
            #expect(time.ut1MinusUTC == 0)
            // Espenak & Meeus 2006 vs Skyfield's Stephenson–Morrison–Hohenkerk 2016 (§2).
            let tolerance = c.scales.jdUTC < 2_415_020.5 ? 5.0 : 1.0
            print("ΔT at \(c.scales.utc): Espenak–Meeus \(time.ttMinusUTC) s, reference \(c.scales.deltaT) s")
            #expect(abs(time.ttMinusUTC - c.scales.deltaT) < tolerance, "\(c.scales.utc)")
        }
    }

    @Test func fallbackUT1IsZeroAndWithinTheBound() throws {
        let file = try fixtureFile()
        let now = try #require(file.cases.first { $0.scales.utc == "2026-12-10T06:00:00Z" })
        let time = try StandardTimeScales().astroTime(julianDateUTC: now.scales.jdUTC)
        #expect(time.ut1MinusUTC == 0)
        for c in file.cases where c.kind.hasPrefix("iers") {
            #expect(abs(c.scales.ut1MinusUTC) < 0.9, "IERS keeps |UT1 − UTC| < 0.9 s: \(c.scales.utc)")
        }
    }

    @Test func outsideSupportedRangeThrows() throws {
        let scales = StandardTimeScales()
        #expect(throws: TimeScaleError.self) { try scales.astroTime(julianDateUTC: 2_378_496.4) }
        #expect(throws: TimeScaleError.self) { try scales.astroTime(julianDateUTC: 2_524_593.5) }
        #expect(throws: TimeScaleError.self) { try scales.astroTime(julianDateUTC: .nan) }
        let first = try scales.astroTime(julianDateUTC: 2_378_496.5)  // 1800-01-01 is supported
        #expect(first.ut1MinusUTC == 0)
    }

    @Test func switchToLeapSecondsIn1972IsSmall() throws {
        let scales = StandardTimeScales()
        let before = try scales.astroTime(julianDateUTC: 2_441_317.5 - 1.0 / 86_400)
        let after = try scales.astroTime(julianDateUTC: 2_441_317.5)
        #expect(abs((before.ttMinusUTC - before.ut1MinusUTC) - (after.ttMinusUTC - after.ut1MinusUTC)) < 0.1)
    }

    @Test func advancedKeepsOffsets() {
        let time = AstroTime(jdUTC: 2_461_384.75, ttMinusUTC: 69.184, ut1MinusUTC: -0.1)
        let later = time.advanced(by: 0.5)
        #expect(abs((later.jdUTC - time.jdUTC) * 86_400 - 0.5) < 1e-4)
        #expect(later.ttMinusUTC == time.ttMinusUTC && later.ut1MinusUTC == time.ut1MinusUTC)
    }

    @Test func invalidUT1TablesThrow() {
        #expect(throws: TimeScaleError.self) { try UT1Table(rows: [UT1Table.Row(mjd: 61_000, ut1MinusUTC: 0)]) }
        #expect(throws: TimeScaleError.self) {
            try UT1Table(rows: [UT1Table.Row(mjd: 41_000, ut1MinusUTC: 0), UT1Table.Row(mjd: 41_001, ut1MinusUTC: 0)])
        }
        #expect(throws: TimeScaleError.self) {
            try UT1Table(rows: [UT1Table.Row(mjd: 61_000, ut1MinusUTC: 0), UT1Table.Row(mjd: 61_000, ut1MinusUTC: 0)])
        }
    }
}
