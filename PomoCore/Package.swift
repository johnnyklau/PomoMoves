// swift-tools-version: 6.2
import PackageDescription

// Platform-independent app logic. Tested on the Mac with `swift test`
// (no simulator, no app host) — see docs/testing.md.
let swiftSettings: [SwiftSetting] = [
    // Mirror the app target's concurrency settings.
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "PomoCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PomoCore", targets: ["PomoCore"])],
    targets: [
        .target(name: "PomoCore", swiftSettings: swiftSettings),
        .testTarget(name: "PomoCoreTests", dependencies: ["PomoCore"], swiftSettings: swiftSettings),
    ],
    swiftLanguageModes: [.v6]
)
