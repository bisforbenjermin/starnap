import Foundation
import StarnapCore

// Owner prompts: P1c (sources, licensing, build pipeline), P2b (frustum queries, < 100 ms).

/// One star as stored in the bundled catalog. Built offline by Tools/catalog-builder.
public struct StarRecord: Hashable, Sendable, Codable {
    public var id: String                 // "hip:11767"
    public var properName: String?        // "Polaris"
    public var bayer: String?             // "α UMi"
    public var position: Equatorial       // ICRS at catalogEpoch
    public var properMotionRA: Double     // mas/yr, includes cos(dec)
    public var properMotionDec: Double    // mas/yr
    public var parallaxMas: Double?
    public var magnitude: Double          // V
    public var colorIndexBV: Double?

    public init(id: String, properName: String?, bayer: String?, position: Equatorial,
                properMotionRA: Double, properMotionDec: Double, parallaxMas: Double?,
                magnitude: Double, colorIndexBV: Double?) {
        self.id = id
        self.properName = properName
        self.bayer = bayer
        self.position = position
        self.properMotionRA = properMotionRA
        self.properMotionDec = properMotionDec
        self.parallaxMas = parallaxMas
        self.magnitude = magnitude
        self.colorIndexBV = colorIndexBV
    }
}

/// Spatially indexed star lookup.
public protocol StarCatalog: Sendable {
    var name: String { get }               // "hipparcos-2007"
    var catalogEpochJulianYear: Double { get }
    /// Stars within `radius` of `center` brighter than `magnitudeLimit`.
    func stars(near center: Equatorial, radius: SkyAngle, magnitudeLimit: Double) -> [StarRecord]
    func star(named query: String) -> StarRecord?
}
