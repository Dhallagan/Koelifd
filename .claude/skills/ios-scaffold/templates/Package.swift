// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "KoelifeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "AgentKit", targets: ["AgentKit"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        // .library(name: "FeatureToday", targets: ["FeatureToday"]),
    ],
    targets: [
        // Pure domain logic. Must build on Linux: no SwiftUI/UIKit/SwiftData imports.
        .target(name: "Core"),
        .target(name: "Persistence", dependencies: ["Core"]),
        .target(name: "AgentKit", dependencies: ["Core"]),
        .target(name: "DesignSystem"),
        // Feature targets: .target(name: "FeatureToday", dependencies: ["Core", "AgentKit", "DesignSystem"]),

        .target(name: "TestSupport", dependencies: ["Core", "AgentKit"], path: "Tests/TestSupport"),
        .testTarget(name: "CoreTests", dependencies: ["Core", "TestSupport"]),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence", "TestSupport"]),
        .testTarget(name: "AgentKitTests", dependencies: ["AgentKit", "TestSupport"]),
    ],
    swiftLanguageModes: [.v6]
)
