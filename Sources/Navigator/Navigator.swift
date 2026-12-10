import Foundation
import StarnapCore
import Pointing
import Fusion

// Owner prompt: P2d: things NOT in view, plus investigation (search, lookup, time scrub).
//
// Threading: off-screen indicators are computed on the frame path (cheap geometry, < 1 ms for the
// handful of pinned targets). Search is async and runs off the frame path.

/// An arrow on the screen edge pointing toward something outside the field of view
/// (including below the horizon, which is shown as "below horizon" rather than hidden).
public struct OffscreenIndicator: Hashable, Sendable, Identifiable {
    public var id: SkyObjectID
    public var label: String
    public var kind: SkyObjectKind
    /// Screen-edge anchor point in normalized VIEW coordinates (0...1, origin top-left, y down) of the
    /// displayed viewport, after SkyOverlay's image → view mapping.
    public var edgeX: Double
    public var edgeY: Double
    /// Angle on screen to rotate the arrow, radians, 0 = up.
    public var screenAngle: Double
    /// Great-circle distance from the view center to the target.
    public var angularDistance: SkyAngle
    public var belowHorizon: Bool

    public init(id: SkyObjectID, label: String, kind: SkyObjectKind, edgeX: Double, edgeY: Double,
                screenAngle: Double, angularDistance: SkyAngle, belowHorizon: Bool) {
        self.id = id
        self.label = label
        self.kind = kind
        self.edgeX = edgeX
        self.edgeY = edgeY
        self.screenAngle = screenAngle
        self.angularDistance = angularDistance
        self.belowHorizon = belowHorizon
    }
}

/// "Where is Jupiter / the ISS / that thing someone reported?"
/// Matches names, Bayer designations, catalog numbers, NORAD ids, callsigns, icao24 and sighting
/// cluster ids. Results are most relevant first; positions are for `observer` at `date` (which may be
/// a scrubbed time, P2d).
public protocol SkySearch: Sendable {
    func search(_ query: String, observer: Observer, at date: Date) async throws -> [SkyCandidate]
}
