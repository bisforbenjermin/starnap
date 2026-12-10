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
/// Produced on the frame path and handed to the main actor for drawing; the main actor only renders.
public struct OverlayLabel: Hashable, Sendable, Identifiable {
    public var id: SkyObjectID
    public var text: String
    /// Normalized VIEW coordinates (0...1, origin top-left, y down) of the displayed viewport.
    public var x: Double
    public var y: Double
    public var status: IdentificationStatus
    public var confidence: Double
    public var dataAgeSeconds: Double?

    public init(id: SkyObjectID, text: String, x: Double, y: Double, status: IdentificationStatus,
                confidence: Double, dataAgeSeconds: Double?) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.status = status
        self.confidence = confidence
        self.dataAgeSeconds = dataAgeSeconds
    }

    public var isUnidentified: Bool { status == .unidentified }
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
