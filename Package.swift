// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Scribe",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "scribe", targets: ["scribe"]),
        .executable(name: "ScribeCoreSmokeTests", targets: ["ScribeCoreSmokeTests"]),
        .executable(name: "ScribeSpeechSmokeTests", targets: ["ScribeSpeechSmokeTests"])
    ],
    targets: [
        .target(
            name: "ScribeCore",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "scribe",
            dependencies: ["ScribeCore"],
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "ScribeCoreSmokeTests",
            dependencies: ["ScribeCore"],
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "ScribeSpeechSmokeTests",
            dependencies: ["ScribeCore"],
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency")
            ]
        )
    ]
)
