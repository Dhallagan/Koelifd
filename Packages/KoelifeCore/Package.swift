// swift-tools-version: 6.0
// Platform-agnostic core of Koelife. Builds and tests on macOS, iOS and Linux (no UI frameworks),
// so cloud sessions and the Linux CI job can run `swift test --package-path Packages/KoelifeCore`.
import PackageDescription

let package = Package(
    name: "KoelifeCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "AgentKit", targets: ["AgentKit"]),
    ],
    targets: [
        .target(name: "Core"),
        .target(name: "Persistence", dependencies: ["Core"]),
        .target(name: "AgentKit", dependencies: ["Core"]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence"]),
        .testTarget(name: "AgentKitTests", dependencies: ["AgentKit"]),
    ],
    swiftLanguageModes: [.v6]
)
