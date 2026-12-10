import Foundation

/// An angle stored in radians (named SkyAngle to avoid clashing with SwiftUI.Angle).
/// Use this instead of bare `Double` at module boundaries so units are never ambiguous.
/// Prompt P1b owns the full coordinate/time-scale spec.
public struct SkyAngle: Hashable, Comparable, Sendable, Codable {
    public var radians: Double

    public init(radians: Double) { self.radians = radians }
    public init(degrees: Double) { self.radians = degrees * .pi / 180 }
    public static func fromArcseconds(_ value: Double) -> SkyAngle { SkyAngle(degrees: value / 3600) }

    public var degrees: Double { radians * 180 / .pi }
    public var arcminutes: Double { degrees * 60 }
    public var arcseconds: Double { degrees * 3600 }

    /// Wrapped to [0, 2π).
    public var normalized: SkyAngle {
        let twoPi = 2 * Double.pi
        var r = radians.truncatingRemainder(dividingBy: twoPi)
        if r < 0 { r += twoPi }
        return SkyAngle(radians: r)
    }

    public static func < (lhs: SkyAngle, rhs: SkyAngle) -> Bool { lhs.radians < rhs.radians }
    public static func + (lhs: SkyAngle, rhs: SkyAngle) -> SkyAngle { SkyAngle(radians: lhs.radians + rhs.radians) }
    public static func - (lhs: SkyAngle, rhs: SkyAngle) -> SkyAngle { SkyAngle(radians: lhs.radians - rhs.radians) }
    public static let zero = SkyAngle(radians: 0)
}
