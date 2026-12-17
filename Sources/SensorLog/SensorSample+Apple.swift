#if canImport(CoreMotion) && canImport(ARKit) && canImport(CoreLocation) && os(iOS)
import ARKit
import CoreLocation
import CoreMotion
import StarnapCore

extension MotionSample {
    public init(_ motion: CMDeviceMotion, referenceFrame: CMAttitudeReferenceFrame) {
        let attitude = motion.attitude.quaternion
        let rate = motion.rotationRate
        let gravity = motion.gravity
        let acceleration = motion.userAcceleration
        let magnetic = motion.magneticField
        let field = magnetic.field
        self.init(
            sensorTime: motion.timestamp,
            referenceFrame: referenceFrame.logName,
            attitude: Quaternion(w: attitude.w, x: attitude.x, y: attitude.y, z: attitude.z),
            rotationRateRadiansPerSecond: Vector3(rate.x, rate.y, rate.z),
            gravityG: Vector3(gravity.x, gravity.y, gravity.z),
            userAccelerationG: Vector3(acceleration.x, acceleration.y, acceleration.z),
            magneticFieldMicrotesla: Vector3(field.x, field.y, field.z),
            magneticFieldAccuracy: Int(magnetic.accuracy.rawValue),
            heading: motion.heading < 0 ? nil : SkyAngle(degrees: motion.heading)
        )
    }
}

private extension CMAttitudeReferenceFrame {
    var logName: String {
        switch self {
        case .xTrueNorthZVertical: return "xTrueNorthZVertical"
        case .xMagneticNorthZVertical: return "xMagneticNorthZVertical"
        case .xArbitraryCorrectedZVertical: return "xArbitraryCorrectedZVertical"
        case .xArbitraryZVertical: return "xArbitraryZVertical"
        default: return "unknown"
        }
    }
}

extension CameraSample {
    public init(_ frame: ARFrame, worldAlignment: ARConfiguration.WorldAlignment) {
        let camera = frame.camera
        let transform = camera.transform.columns
        let calibration = camera.intrinsics.columns
        let size = camera.imageResolution
        self.init(
            sensorTime: frame.timestamp,
            worldAlignment: worldAlignment.logName,
            trackingState: camera.trackingState.logName,
            cameraTransform: [transform.0, transform.1, transform.2, transform.3].flatMap {
                [Double($0.x), Double($0.y), Double($0.z), Double($0.w)]
            },
            intrinsics: [calibration.0, calibration.1, calibration.2].flatMap {
                [Double($0.x), Double($0.y), Double($0.z)]
            },
            imageWidthPixels: Int(size.width),
            imageHeightPixels: Int(size.height),
            exposureDurationSeconds: camera.exposureDuration
        )
    }
}

private extension ARConfiguration.WorldAlignment {
    var logName: String {
        switch self {
        case .gravityAndHeading: return "gravityAndHeading"
        case .gravity: return "gravity"
        case .camera: return "camera"
        @unknown default: return "unknown"
        }
    }
}

private extension ARCamera.TrackingState {
    var logName: String {
        switch self {
        case .normal: return "normal"
        case .notAvailable: return "notAvailable"
        case .limited(let reason):
            switch reason {
            case .initializing: return "limited:initializing"
            case .excessiveMotion: return "limited:excessiveMotion"
            case .insufficientFeatures: return "limited:insufficientFeatures"
            case .relocalizing: return "limited:relocalizing"
            @unknown default: return "limited:unknown"
            }
        @unknown default: return "unknown"
        }
    }
}

extension LocationSample {
    public init(_ location: CLLocation, sensorTime: Double) {
        // A negative height can be valid. Vertical accuracy determines availability.
        let accuracy = location.verticalAccuracy
        self.init(
            sensorTime: sensorTime,
            timestamp: location.timestamp,
            latitude: SkyAngle(degrees: location.coordinate.latitude),
            longitude: SkyAngle(degrees: location.coordinate.longitude),
            ellipsoidalHeightMeters: accuracy > 0 ? location.ellipsoidalAltitude : nil,
            altitudeMSLMeters: accuracy > 0 ? location.altitude : nil,
            horizontalAccuracyMeters: location.horizontalAccuracy,
            verticalAccuracyMeters: accuracy < 0 ? nil : accuracy
        )
    }
}

extension HeadingSample {
    public init(_ heading: CLHeading, sensorTime: Double, headingOrientation: CLDeviceOrientation) {
        self.init(
            sensorTime: sensorTime,
            timestamp: heading.timestamp,
            trueHeading: heading.trueHeading < 0 ? nil : SkyAngle(degrees: heading.trueHeading),
            magneticHeading: SkyAngle(degrees: heading.magneticHeading),
            headingAccuracy: heading.headingAccuracy < 0 ? nil : SkyAngle(degrees: heading.headingAccuracy),
            rawMagnetometerMicrotesla: Vector3(heading.x, heading.y, heading.z),
            headingOrientation: headingOrientation.logName
        )
    }
}

private extension CLDeviceOrientation {
    var logName: String {
        switch self {
        case .unknown: return "unknown"
        case .portrait: return "portrait"
        case .portraitUpsideDown: return "portraitUpsideDown"
        case .landscapeLeft: return "landscapeLeft"
        case .landscapeRight: return "landscapeRight"
        case .faceUp: return "faceUp"
        case .faceDown: return "faceDown"
        @unknown default: return "unknown"
        }
    }
}
#endif
