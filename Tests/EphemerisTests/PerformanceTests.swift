import Foundation
import Testing
@testable import Ephemeris
import StarnapCore

/// Deterministic pseudo-random numbers (SplitMix64), so the benchmark catalog never changes.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A synthetic catalog spread uniformly over the sky, with Hipparcos-like proper motions and
/// parallaxes; a quarter without parallax and half without radial velocity.
func syntheticCatalog(count: Int) -> [CatalogAstrometry] {
    var rng = SplitMix64(state: 20_261_217)
    return (0..<count).map { index in
        let ra = Double.random(in: 0..<360, using: &rng)
        let dec = asin(Double.random(in: -1...1, using: &rng)) * 180 / Double.pi
        return CatalogAstrometry(
            position: Equatorial(rightAscension: SkyAngle(degrees: ra), declination: SkyAngle(degrees: dec), frame: .icrs),
            epochJulianYear: 2016, properMotionRAcosDecMasPerYear: Double.random(in: -200...200, using: &rng),
            properMotionDecMasPerYear: Double.random(in: -200...200, using: &rng),
            parallaxMas: index % 4 == 0 ? nil : Double.random(in: 0.5...100, using: &rng),
            radialVelocityKmPerSecond: index % 2 == 0 ? nil : Double.random(in: -60...60, using: &rng))
    }
}

@Suite("Performance", .serialized)
struct PerformanceTests {
    /// P1b acceptance: 5,000 stars to refracted alt/az, p95 < 5 ms on CI. Includes building the
    /// per-instant frame (Earth orientation, observer state), as the star provider does once per update.
    @Test func fiveThousandStarsUnderFiveMilliseconds() {
        let catalog = syntheticCatalog(count: 5_000)
        let transformer = StandardFrameTransformer()
        let observer = Observer(latitude: SkyAngle(degrees: 39.7392), longitude: SkyAngle(degrees: -104.9903),
                                heightMeters: 1_609, horizontalAccuracyMeters: 5)
        var time = AstroTime(jdUTC: 2_461_384.75, ttMinusUTC: 69.184, ut1MinusUTC: -0.1)
        let clock = ContinuousClock()
        var milliseconds: [Double] = []
        var checksum = 0.0
        for run in 0..<220 {
            time = time.advanced(by: 1.0 / 60)
            let elapsed = clock.measure {
                let result = transformer.horizontal(of: catalog, observer: observer, time: time, atmosphere: .standard)
                checksum += result[run % result.count].altitude.radians
            }
            if run >= 20 {  // warm-up runs are not timed
                milliseconds.append(Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15)
            }
        }
        milliseconds.sort()
        let p50 = milliseconds[milliseconds.count / 2], p95 = milliseconds[milliseconds.count * 95 / 100]
        print(String(format: "5,000 stars: p50 %.3f ms, p95 %.3f ms over %d runs (checksum %.3f)", p50, p95,
                     milliseconds.count, checksum))
        #expect(p95 < 5, "p95 \(p95) ms")
    }
}
