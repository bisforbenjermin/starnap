import Foundation
import StarnapCore

/// The reference `FrameTransformer` (docs/COORDINATES.md). Each call builds a `TopocentricFrame`;
/// providers that evaluate many targets per instant should build the frame once and call it directly.
public struct StandardFrameTransformer: FrameTransformer {
    public init() {}

    public func horizontal(of object: CatalogAstrometry, observer: Observer, time: AstroTime,
                           atmosphere: Atmosphere?) -> Horizontal {
        TopocentricFrame(observer: observer, time: time).horizontal(of: object, atmosphere: atmosphere)
    }

    public func horizontal(of objects: [CatalogAstrometry], observer: Observer, time: AstroTime,
                           atmosphere: Atmosphere?) -> [Horizontal] {
        TopocentricFrame(observer: observer, time: time).horizontal(of: objects, atmosphere: atmosphere)
    }

    public func horizontal(fromTEMEPositionMeters position: Vector3, observer: Observer, time: AstroTime,
                           atmosphere: Atmosphere?) -> (horizontal: Horizontal, rangeMeters: Double) {
        TopocentricFrame(observer: observer, time: time).horizontal(fromTEMEPositionMeters: position,
                                                                    atmosphere: atmosphere)
    }

    public func horizontal(fromGeodeticLatitude latitude: SkyAngle, longitude: SkyAngle, heightMeters: Double,
                           observer: Observer, atmosphere: Atmosphere?) -> (horizontal: Horizontal, rangeMeters: Double) {
        ObserverFrame(observer: observer).horizontal(fromGeodeticLatitude: latitude, longitude: longitude,
                                                     heightMeters: heightMeters, atmosphere: atmosphere)
    }
}
