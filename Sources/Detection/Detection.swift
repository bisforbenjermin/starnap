import Foundation
import StarnapCore

// Owner prompt: P4a (on-device CV). Core ML / Vision framework code goes behind `#if canImport(CoreML)`
// in `*+Apple.swift` files.
// Note: this module is deliberately NOT named "Vision" to avoid clashing with Apple's framework.
//
// Threading: detection runs OFF the frame path in its own actor, on every Nth camera frame, with at
// most one inference in flight (`DetectionScheduler`); frames that arrive while it is busy are
// dropped, never queued. Results go to the frame path through a `LatestValue`, together with the
// camera pose at capture time (Fusion's `PosedDetections`), because the phone has moved by the time
// the result arrives.

/// A camera image handed to a detector, already downscaled to the model's input size by the Apple
/// adapter and rotated UPRIGHT (same orientation as `ImagePoint`). Copying a ~640 px frame is cheap;
/// full-resolution buffers never cross this boundary.
public struct ImageFrame: Sendable {
    public enum PixelFormat: String, Sendable, Codable {
        /// 8-bit luminance, 1 byte per pixel (night point-source detector).
        case luma8
        /// 8-bit BGRA, 4 bytes per pixel.
        case bgra8
    }

    public var widthPixels: Int
    public var heightPixels: Int
    public var bytesPerRow: Int
    public var pixelFormat: PixelFormat
    public var pixels: Data
    /// Capture time of the camera frame (UTC).
    public var captureTime: Date

    public init(widthPixels: Int, heightPixels: Int, bytesPerRow: Int, pixelFormat: PixelFormat,
                pixels: Data, captureTime: Date) {
        self.widthPixels = widthPixels
        self.heightPixels = heightPixels
        self.bytesPerRow = bytesPerRow
        self.pixelFormat = pixelFormat
        self.pixels = pixels
        self.captureTime = captureTime
    }
}

/// One thing the camera model saw in one frame.
public struct DetectedObject: Hashable, Sendable, Codable, Identifiable {
    /// Axis-aligned box in normalized upright image coordinates (see `ImagePoint`):
    /// (x, y) is the TOP-LEFT corner; width and height are fractions of the image size.
    public struct Box: Hashable, Sendable, Codable {
        public var x: Double, y: Double, width: Double, height: Double
        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x; self.y = y; self.width = width; self.height = height
        }
        public var center: ImagePoint { ImagePoint(x: x + width / 2, y: y + height / 2) }
    }

    /// Per-frame id. Track ids (`cv:<uuid>`) are assigned later by the tracker in Fusion (P4b).
    public var id: UUID
    /// Model class name, e.g. "bird", "aircraft", "point_light".
    public var label: String
    /// The model class mapped to a sky kind (`.unknown` for "point_light", "lens_artifact", ...).
    public var kind: SkyObjectKind
    /// Raw model score in 0...1 (NOT calibrated; P4b calibrates).
    public var confidence: Double
    public var boundingBox: Box
    /// Capture time of the frame (UTC), not the time inference finished.
    public var timestamp: Date
    /// Model name and version, e.g. "yolox-sky-v1@<sha>" or "pointsource-v1". Goes into `Provenance.source`.
    public var model: String
    /// For point sources: instrumental magnitude (−2.5·log10 of summed counts, uncalibrated). nil otherwise.
    public var instrumentalMagnitude: Double?

    public init(id: UUID, label: String, kind: SkyObjectKind, confidence: Double, boundingBox: Box,
                timestamp: Date, model: String, instrumentalMagnitude: Double? = nil) {
        self.id = id
        self.label = label
        self.kind = kind
        self.confidence = confidence
        self.boundingBox = boundingBox
        self.timestamp = timestamp
        self.model = model
        self.instrumentalMagnitude = instrumentalMagnitude
    }
}

/// A detector (Core ML model, night point-source detector, or a test fake).
/// Called from the detection actor only, one frame at a time. Budget: ≤ 15 ms per call on an A15.
public protocol ObjectDetector: Sendable {
    var modelName: String { get }
    func detect(_ frame: ImageFrame) async throws -> [DetectedObject]
}
