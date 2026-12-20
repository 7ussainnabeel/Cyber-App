// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AegisPlatform",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "AegisCore", targets: ["AegisCore"]),
        .library(name: "AegisSecurity", targets: ["AegisSecurity"]),
        .library(name: "AegisPersistence", targets: ["AegisPersistence"]),
        .library(name: "AegisSynchronization", targets: ["AegisSynchronization"]),
        .library(name: "AegisNetworking", targets: ["AegisNetworking"]),
        .library(name: "AegisHardware", targets: ["AegisHardware"]),
        .library(name: "AegisFeatures", targets: ["AegisFeatures"]),
    ],
    targets: [
        .target(
            name: "AegisCore",
            path: "Core"
        ),
        .target(
            name: "AegisSecurity",
            dependencies: ["AegisCore"],
            path: "Security"
        ),
        .target(
            name: "AegisPersistence",
            dependencies: ["AegisCore", "AegisSecurity"],
            path: "Persistence"
        ),
        .target(
            name: "AegisSynchronization",
            dependencies: ["AegisCore", "AegisPersistence", "AegisSecurity"],
            path: "Synchronization"
        ),
        .target(
            name: "AegisNetworking",
            dependencies: ["AegisCore"],
            path: "Networking"
        ),
        .target(
            name: "AegisHardware",
            dependencies: ["AegisCore", "AegisSecurity"],
            path: "Hardware"
        ),
        .target(
            name: "AegisFeatures",
            dependencies: [
                "AegisCore",
                "AegisSecurity",
                "AegisPersistence",
                "AegisSynchronization",
                "AegisNetworking",
                "AegisHardware"
            ],
            path: "Features"
        ),
        .testTarget(
            name: "AegisTests",
            dependencies: [
                "AegisCore",
                "AegisSecurity",
                "AegisPersistence",
                "AegisSynchronization",
                "AegisNetworking",
                "AegisHardware",
                "AegisFeatures"
            ],
            path: "Tests"
        )
    ]
)
