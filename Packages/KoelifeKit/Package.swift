// swift-tools-version: 6.0
// iOS UI layer of Koelife. Depends on the platform-agnostic KoelifeCore package.
// Build and test with xcodebuild on an iOS Simulator destination (see /ios-build).
import PackageDescription

let package = Package(
    name: "KoelifeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "LifeKit", targets: ["LifeKit"]),
        .library(name: "VoiceInput", targets: ["VoiceInput"]),
        .library(name: "FeatureReset", targets: ["FeatureReset"]),
        .library(name: "FeatureCoach", targets: ["FeatureCoach"]),
        .library(name: "FeatureFutures", targets: ["FeatureFutures"]),
    ],
    dependencies: [
        .package(path: "../KoelifeCore"),
    ],
    targets: [
        .target(name: "DesignSystem"),
        .target(name: "LifeKit", dependencies: [
            .product(name: "Core", package: "KoelifeCore"),
            .product(name: "AgentKit", package: "KoelifeCore"),
        ]),
        .target(name: "VoiceInput", dependencies: ["DesignSystem"]),
        .target(
            name: "FeatureReset",
            dependencies: ["LifeKit", "DesignSystem", "VoiceInput", .product(name: "Core", package: "KoelifeCore")]
        ),
        .target(
            name: "FeatureCoach",
            dependencies: ["LifeKit", "DesignSystem", "VoiceInput", .product(name: "Core", package: "KoelifeCore")]
        ),
        .target(
            name: "FeatureFutures",
            dependencies: ["LifeKit", "DesignSystem", "VoiceInput", .product(name: "Core", package: "KoelifeCore")]
        ),
        .testTarget(name: "LifeKitTests", dependencies: [
            "LifeKit",
            .product(name: "Core", package: "KoelifeCore"),
            .product(name: "Persistence", package: "KoelifeCore"),
            .product(name: "AgentKit", package: "KoelifeCore"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
