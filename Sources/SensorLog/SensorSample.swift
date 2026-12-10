import Foundation
import StarnapCore

// Sensor-replay format, version 1. Spec: docs/SENSOR_LOG.md (ADR 0007). GUARDED: this file defines
// the recorded format that P2a/P2c fixtures depend on; only Opus-tier tasks change it, and any change
// bumps `SensorLogHeader.currentVersion`.
//
// Rule: samples hold what the Apple APIs report, in the APIs' own reference frames, converted only to
// SI units and `SkyAngle`. All frame conversion happens in pure Swift (Pointing), so it is tested on
// Linux against recordings. `sensorTime` is seconds on the device's monotonic sensor clock (the clock
// of `CMLogItem.timestamp` and `ARFrame.timestamp`); the header maps it to UTC.

/// First line of every sensor log.
public struct SensorLogHeader: Hashable, Sendable, Codable {
    public static let formatName = "starnap-sensorlog"
    public static let currentVersion = 1

    /// Always `formatName`.
    public var format: String
    /// Readers reject versions they do not know.
    public var version: Int
    /// UTC wall-clock time corresponding to `sensorTimeAtRecordedAt`.
    public var recordedAt: Date
    /// Sensor-clock reading (seconds) at the same instant as `recordedAt`.
    /// UTC of any sample = recordedAt + (sample.sensorTime − sensorTimeAtRecordedAt).
    public var sensorTimeAtRecordedAt: Double
    /// How `recordedAt` was obtained: "device-clock", "ntp", "gnss".
    public var timeSource: String
    /// Measured device-clock error (device − true UTC), seconds, when `timeSource` measured it.
    public var clockOffsetSeconds: Double?
    /// Hardware model identifier, e.g. "iPhone14,2".
    public var deviceModel: String
    public var osVersion: String
    public var appBuild: String
    public var notes: String?

    public init(recordedAt: Date, sensorTimeAtRecordedAt: Double, timeSource: String, clockOffsetSeconds: Double?,
                deviceModel: String, osVersion: String, appBuild: String, notes: String? = nil,
                format: String = SensorLogHeader.formatName, version: Int = SensorLogHeader.currentVersion) {
        self.format = format
        self.version = version
        self.recordedAt = recordedAt
        self.sensorTimeAtRecordedAt = sensorTimeAtRecordedAt
        self.timeSource = timeSource
        self.clockOffsetSeconds = clockOffsetSeconds
        self.deviceModel = deviceModel
        self.osVersion = osVersion
        self.appBuild = appBuild
        self.notes = notes
    }
}

/// `CMDeviceMotion`, as reported.
public struct MotionSample: Hashable, Sendable, Codable {
    public var sensorTime: Double
    /// The `CMAttitudeReferenceFrame` in use: "xTrueNorthZVertical", "xMagneticNorthZVertical",
    /// "xArbitraryCorrectedZVertical" or "xArbitraryZVertical".
    public var referenceFrame: String
    /// `CMAttitude.quaternion` copied verbatim (same meaning as CoreMotion; only the field order of
    /// our `Quaternion` is w-first).
    public var attitude: Quaternion
    /// Device frame, radians per second.
    public var rotationRateRadiansPerSecond: Vector3
    /// Device frame, in units of standard gravity (g), as CoreMotion reports.
    public var gravityG: Vector3
    /// Device frame, g.
    public var userAccelerationG: Vector3
    /// `CMCalibratedMagneticField.field`, device frame, microtesla. nil when unavailable.
    public var magneticFieldMicrotesla: Vector3?
    /// `CMMagneticFieldCalibrationAccuracy` raw value: -1 uncalibrated, 0 low, 1 medium, 2 high.
    public var magneticFieldAccuracy: Int?
    /// `CMDeviceMotion.heading` relative to the reference frame's north. nil when CoreMotion reports -1.
    public var heading: SkyAngle?

    public init(sensorTime: Double, referenceFrame: String, attitude: Quaternion, rotationRateRadiansPerSecond: Vector3,
                gravityG: Vector3, userAccelerationG: Vector3, magneticFieldMicrotesla: Vector3?,
                magneticFieldAccuracy: Int?, heading: SkyAngle?) {
        self.sensorTime = sensorTime
        self.referenceFrame = referenceFrame
        self.attitude = attitude
        self.rotationRateRadiansPerSecond = rotationRateRadiansPerSecond
        self.gravityG = gravityG
        self.userAccelerationG = userAccelerationG
        self.magneticFieldMicrotesla = magneticFieldMicrotesla
        self.magneticFieldAccuracy = magneticFieldAccuracy
        self.heading = heading
    }
}

/// `ARFrame` / `ARCamera`, as reported (sensor-native landscape image orientation).
public struct CameraSample: Hashable, Sendable, Codable {
    public var sensorTime: Double
    /// `ARWorldTrackingConfiguration.worldAlignment`: "gravityAndHeading", "gravity" or "camera".
    public var worldAlignment: String
    /// "normal", "notAvailable", or "limited:<reason>" (reason as ARKit names it).
    public var trackingState: String
    /// `ARCamera.transform` (world ← camera), 16 values, COLUMN-major like simd_float4x4.
    public var cameraTransform: [Double]
    /// `ARCamera.intrinsics`, pixels, 9 values, COLUMN-major like simd_float3x3.
    public var intrinsics: [Double]
    /// `ARCamera.imageResolution`, sensor-native orientation (landscape).
    public var imageWidthPixels: Int
    public var imageHeightPixels: Int
    public var exposureDurationSeconds: Double?

    public init(sensorTime: Double, worldAlignment: String, trackingState: String, cameraTransform: [Double],
                intrinsics: [Double], imageWidthPixels: Int, imageHeightPixels: Int, exposureDurationSeconds: Double?) {
        self.sensorTime = sensorTime
        self.worldAlignment = worldAlignment
        self.trackingState = trackingState
        self.cameraTransform = cameraTransform
        self.intrinsics = intrinsics
        self.imageWidthPixels = imageWidthPixels
        self.imageHeightPixels = imageHeightPixels
        self.exposureDurationSeconds = exposureDurationSeconds
    }
}

/// `CLLocation`, as reported.
public struct LocationSample: Hashable, Sendable, Codable {
    /// Sensor-clock time the app received the fix.
    public var sensorTime: Double
    /// `CLLocation.timestamp` (UTC).
    public var timestamp: Date
    public var latitude: SkyAngle
    /// East-positive.
    public var longitude: SkyAngle
    /// `CLLocation.ellipsoidalAltitude`, meters above WGS84. nil when not available.
    public var ellipsoidalHeightMeters: Double?
    /// `CLLocation.altitude` (above mean sea level), meters.
    public var altitudeMSLMeters: Double?
    public var horizontalAccuracyMeters: Double
    /// nil when CoreLocation reports a negative (invalid) value.
    public var verticalAccuracyMeters: Double?

    public init(sensorTime: Double, timestamp: Date, latitude: SkyAngle, longitude: SkyAngle,
                ellipsoidalHeightMeters: Double?, altitudeMSLMeters: Double?, horizontalAccuracyMeters: Double,
                verticalAccuracyMeters: Double?) {
        self.sensorTime = sensorTime
        self.timestamp = timestamp
        self.latitude = latitude
        self.longitude = longitude
        self.ellipsoidalHeightMeters = ellipsoidalHeightMeters
        self.altitudeMSLMeters = altitudeMSLMeters
        self.horizontalAccuracyMeters = horizontalAccuracyMeters
        self.verticalAccuracyMeters = verticalAccuracyMeters
    }
}

/// `CLHeading`, as reported.
public struct HeadingSample: Hashable, Sendable, Codable {
    public var sensorTime: Double
    /// `CLHeading.timestamp` (UTC).
    public var timestamp: Date
    /// nil when CoreLocation reports a negative (invalid) true heading.
    public var trueHeading: SkyAngle?
    public var magneticHeading: SkyAngle
    /// 1-sigma-ish error as CoreLocation reports it; nil when negative (invalid).
    public var headingAccuracy: SkyAngle?
    /// `CLHeading.x/y/z`, device frame, microtesla.
    public var rawMagnetometerMicrotesla: Vector3
    /// `CLLocationManager.headingOrientation` in effect: "portrait", "landscapeLeft", ...
    public var headingOrientation: String

    public init(sensorTime: Double, timestamp: Date, trueHeading: SkyAngle?, magneticHeading: SkyAngle,
                headingAccuracy: SkyAngle?, rawMagnetometerMicrotesla: Vector3, headingOrientation: String) {
        self.sensorTime = sensorTime
        self.timestamp = timestamp
        self.trueHeading = trueHeading
        self.magneticHeading = magneticHeading
        self.headingAccuracy = headingAccuracy
        self.rawMagnetometerMicrotesla = rawMagnetometerMicrotesla
        self.headingOrientation = headingOrientation
    }
}

/// UI state that changes how the image maps to the device: logged at start and on every change.
public struct OrientationSample: Hashable, Sendable, Codable {
    public var sensorTime: Double
    /// "portrait", "portraitUpsideDown", "landscapeLeft" or "landscapeRight" (UIInterfaceOrientation names).
    public var interfaceOrientation: String
    /// "back" or "front".
    public var cameraPosition: String

    public init(sensorTime: Double, interfaceOrientation: String, cameraPosition: String) {
        self.sensorTime = sensorTime
        self.interfaceOrientation = interfaceOrientation
        self.cameraPosition = cameraPosition
    }
}

/// Ground truth or notes added while recording (field-test protocol, P2c): "I am centering Polaris".
public struct AnnotationSample: Hashable, Sendable, Codable {
    public var sensorTime: Double
    /// "centered" (target is at the image center), "tapped" (target is at `imagePoint`), or "note".
    public var kind: String
    public var target: SkyObjectID?
    public var imagePoint: ImagePoint?
    public var note: String?

    public init(sensorTime: Double, kind: String, target: SkyObjectID?, imagePoint: ImagePoint?, note: String?) {
        self.sensorTime = sensorTime
        self.kind = kind
        self.target = target
        self.imagePoint = imagePoint
        self.note = note
    }
}

/// One line of a sensor log after the header. On disk: `{"type":"<case name>", ...payload fields}`.
public enum SensorSample: Hashable, Sendable {
    case motion(MotionSample)
    case camera(CameraSample)
    case location(LocationSample)
    case heading(HeadingSample)
    case orientation(OrientationSample)
    case annotation(AnnotationSample)

    /// The `"type"` value written on disk for each case.
    public static let typeNames = ["motion", "camera", "location", "heading", "orientation", "annotation"]

    public var sensorTime: Double {
        switch self {
        case .motion(let s): return s.sensorTime
        case .camera(let s): return s.sensorTime
        case .location(let s): return s.sensorTime
        case .heading(let s): return s.sensorTime
        case .orientation(let s): return s.sensorTime
        case .annotation(let s): return s.sensorTime
        }
    }

    public var typeName: String {
        switch self {
        case .motion: return "motion"
        case .camera: return "camera"
        case .location: return "location"
        case .heading: return "heading"
        case .orientation: return "orientation"
        case .annotation: return "annotation"
        }
    }
}

/// A whole recording: header plus samples in nondecreasing `sensorTime` order.
public struct SensorLog: Hashable, Sendable {
    public var header: SensorLogHeader
    public var samples: [SensorSample]

    public init(header: SensorLogHeader, samples: [SensorSample]) {
        self.header = header
        self.samples = samples
    }

    /// UTC time of a sensor-clock reading, using the header's anchor.
    public func utc(atSensorTime sensorTime: Double) -> Date {
        header.recordedAt.addingTimeInterval(sensorTime - header.sensorTimeAtRecordedAt)
    }
}
