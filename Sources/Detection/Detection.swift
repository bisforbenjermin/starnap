import Foundation
import StarnapCore

// Owner prompt: P4a (on-device CV). Core ML / Vision framework code goes behind `#if canImport(CoreML)`.
// Note: this module is deliberately NOT named "Vision" to avoid clashing with Apple's framework.

/// One thing the camera model saw, in normalized image coordinates.
public struct DetectedObject: Hashable, Sendable, Codable, Identifiable {
    public var id: UUID
    public var label: String              // model class, e.g. "bird", "aircraft", "point_light"
    public var confidence: Double         // raw model score (NOT calibrated; P4b calibrates)
    public var boundingBox: Box
    public var timestamp: Date
    public var model: String              // "yolox-sky-v1@<sha>"

    public struct Box: Hashable, Sendable, Codable {
        public var x: Double, y: Double, width: Double, height: Double
        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x; self.y = y; self.width = width; self.height = height
        }
    }

    public init(id: UUID, label: String, confidence: Double, boundingBox: Box, timestamp: Date, model: String) {
        self.id = id
        self.label = label
        self.confidence = confidence
        self.boundingBox = boundingBox
        self.timestamp = timestamp
        self.model = model
    }
}

public protocol ObjectDetector: Sendable {
    var modelName: String { get }
    /// Pixel buffer is passed as opaque bytes here to keep the module platform-neutral.
    func detect(frame: Data, width: Int, height: Int, timestamp: Date) async throws -> [DetectedObject]
}
