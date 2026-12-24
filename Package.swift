// swift-tools-version:6.0

import PackageDescription

let package = Package(
    name: "FoundationX",
    platforms: [
        .iOS(.v14),
        .macOS(.v11),
        .watchOS(.v9),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "FoundationX",
            targets: ["FoundationX"]
        ),
    ],
    targets: [
        .target(
            name: "FoundationX"
        ),
        .testTarget(
            name: "FoundationXTests",
            dependencies: ["FoundationX"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
