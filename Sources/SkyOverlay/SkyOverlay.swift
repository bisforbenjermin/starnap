import Foundation
import StarnapCore
import Pointing
import Fusion
import Navigator
#if canImport(ARKit) && canImport(SwiftUI) && os(iOS)
import ARKit
import SwiftUI
#endif

// Owner prompts: P2b (label rendering), P2d (off-screen arrows), P3d (tap-for-details).
// ARKit / SwiftUI views live behind `#if canImport(ARKit)` so the package still builds on Linux.

/// Render-ready label, decoupled from ARKit so layout logic is testable anywhere.
public struct OverlayLabel: Hashable, Sendable, Identifiable {
    public var id: String
    public var text: String
    public var x: Double                  // normalized screen
    public var y: Double
    public var confidence: Double
    public var dataAgeSeconds: Double?
    public var isUnidentified: Bool

    public init(id: String, text: String, x: Double, y: Double, confidence: Double,
                dataAgeSeconds: Double?, isUnidentified: Bool) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.confidence = confidence
        self.dataAgeSeconds = dataAgeSeconds
        self.isUnidentified = isUnidentified
    }
}

#if canImport(ARKit) && canImport(SwiftUI) && os(iOS)
/// Placeholder AR view. P2b replaces this with the real camera + overlay pipeline.
public struct SkyARView: View {
    public init() {}
    public var body: some View {
        Text("Starnap overlay goes here")
    }
}
#endif
