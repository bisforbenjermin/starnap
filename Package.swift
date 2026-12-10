// swift-tools-version: 6.0
// Starnap: point your phone at the sky and see what is there.
//
// Module layering (lower layers never import higher ones):
//   L0  StarnapCore                       shared value types, units, provenance, no platform deps
//   L1  Ephemeris, Catalogs, Satellites,   pure-Swift math + data; must build and test on Linux
//       Aircraft, SkyConditions, Verification
//   L2  Pointing, Detection, Fusion, Navigator, Sightings
//   L3  SkyOverlay                         ARKit / SwiftUI rendering (Apple platforms only)
//   App (Xcode target, see project.yml)    composes everything
//
// Rule: anything that can be pure Swift + Foundation stays pure, so cheap-model runners on
// Linux containers can build and test it. Apple-only code goes behind `#if canImport(...)`.
import PackageDescription

let strict: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
]

let package = Package(
    name: "Starnap",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "StarnapKit", targets: [
            "StarnapCore", "Ephemeris", "Catalogs", "Satellites", "Aircraft", "SkyConditions",
            "Verification", "Pointing", "Detection", "Fusion", "Navigator", "Sightings",
            "SkyOverlay",
        ]),
    ],
    targets: [
        .target(name: "StarnapCore", swiftSettings: strict),

        .target(name: "Ephemeris", dependencies: ["StarnapCore"], swiftSettings: strict),
        .target(name: "Catalogs", dependencies: ["StarnapCore"], swiftSettings: strict),
        .target(name: "Satellites", dependencies: ["StarnapCore", "Ephemeris"], swiftSettings: strict),
        .target(name: "Aircraft", dependencies: ["StarnapCore"], swiftSettings: strict),
        .target(name: "SkyConditions", dependencies: ["StarnapCore", "Ephemeris"], swiftSettings: strict),
        .target(name: "Verification", dependencies: ["StarnapCore"], swiftSettings: strict),

        .target(name: "Pointing", dependencies: ["StarnapCore", "Ephemeris"], swiftSettings: strict),
        .target(name: "Detection", dependencies: ["StarnapCore"], swiftSettings: strict),
        .target(name: "Fusion", dependencies: [
            "StarnapCore", "Ephemeris", "Catalogs", "Satellites", "Aircraft", "Detection", "Pointing",
        ], swiftSettings: strict),
        .target(name: "Navigator", dependencies: ["StarnapCore", "Pointing", "Fusion"], swiftSettings: strict),
        .target(name: "Sightings", dependencies: ["StarnapCore", "Verification", "Ephemeris"], swiftSettings: strict),

        .target(name: "SkyOverlay", dependencies: [
            "StarnapCore", "Pointing", "Fusion", "Navigator",
        ], swiftSettings: strict),

        .testTarget(name: "StarnapCoreTests", dependencies: ["StarnapCore"]),
        .testTarget(name: "EphemerisTests", dependencies: ["Ephemeris"], resources: [.copy("Fixtures")]),
        .testTarget(name: "CatalogsTests", dependencies: ["Catalogs"]),
        .testTarget(name: "SatellitesTests", dependencies: ["Satellites"]),
        .testTarget(name: "AircraftTests", dependencies: ["Aircraft"]),
        .testTarget(name: "VerificationTests", dependencies: ["Verification"]),
        .testTarget(name: "PointingTests", dependencies: ["Pointing"]),
        .testTarget(name: "FusionTests", dependencies: ["Fusion"]),
        .testTarget(name: "NavigatorTests", dependencies: ["Navigator"]),
        .testTarget(name: "SightingsTests", dependencies: ["Sightings"]),
    ]
)
