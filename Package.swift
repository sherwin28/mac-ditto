// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacDitto",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MacDitto", targets: ["MacDitto"]),
        .executable(name: "macditto-ctl", targets: ["macditto-ctl"])
    ],
    targets: [
        .executableTarget(
            name: "MacDitto",
            path: "Sources/MacDitto",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "macditto-ctl",
            path: "Sources/macditto-ctl",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
