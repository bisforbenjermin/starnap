import Foundation
import StarnapCore

// Owner prompts: P1c (sources, licensing, build pipeline), P2b (frustum queries, < 100 ms).
//
// Threading: a loaded catalog is immutable and thread-safe. Loading (disk I/O, decompression) is
// async and happens at app start, never on the frame path. Queries are synchronous and run in the
// star provider at ~1 Hz, off the frame path.

/// One star as stored in the bundled catalog. Built offline by Tools/catalog-builder.
public struct StarRecord: Hashable, Sendable, Codable {
    /// `hip:<n>`; see the id namespaces in docs/ARCHITECTURE.md.
    public var id: SkyObjectID
    /// IAU-WGSN proper name, e.g. "Polaris".
    public var properName: String?
    /// Bayer/Flamsteed designation, e.g. "α UMi".
    public var bayer: String?
    /// ICRS astrometry at the catalog epoch, with proper motion and parallax.
    public var astrometry: CatalogAstrometry
    /// Johnson V magnitude.
    public var magnitude: Double
    public var colorIndexBV: Double?

    public init(id: SkyObjectID, properName: String?, bayer: String?, astrometry: CatalogAstrometry,
                magnitude: Double, colorIndexBV: Double?) {
        self.id = id
        self.properName = properName
        self.bayer = bayer
        self.astrometry = astrometry
        self.magnitude = magnitude
        self.colorIndexBV = colorIndexBV
    }
}

/// Spatially indexed star lookup.
public protocol StarCatalog: Sendable {
    /// Dataset and version, used as `Provenance.source`, e.g. "hipparcos-2007".
    var name: String { get }
    /// Stars whose catalog position is within `radius` of `center` (ICRS) and brighter than
    /// `magnitudeLimit` (V). Proper motion is NOT applied here; pad `radius` by the largest proper
    /// motion over the time span if it matters (it does not for Hipparcos at our accuracy).
    func stars(near center: Equatorial, radius: SkyAngle, magnitudeLimit: Double) -> [StarRecord]
    /// Lookup by proper name, Bayer designation or HIP number, case-insensitive. Used by search (P2d).
    func star(named query: String) -> StarRecord?
}
