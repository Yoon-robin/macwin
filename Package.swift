// swift-tools-version: 5.10
import PackageDescription

// DXMT은 macOS 15부터 CS2 화면을 그린다. 14에서는 검은 화면만 나와서 최소 버전을 15로 둔다.
let package = Package(
    name: "macwin",
    platforms: [.macOS("15.0")],
    products: [
        .executable(name: "Macwin", targets: ["Macwin"]),
    ],
    targets: [
        .target(name: "HighballKit", path: "Sources/HighballKit", swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]),
        .target(name: "MacwinCore", dependencies: ["HighballKit"], swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]),
        .executableTarget(name: "Macwin", dependencies: ["MacwinCore"], swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]),
        .testTarget(name: "HighballKitTests", dependencies: ["HighballKit"], path: "Tests/HighballKitTests"),
        .testTarget(name: "MacwinCoreTests", dependencies: ["MacwinCore", "HighballKit"], path: "Tests/MacwinCoreTests"),
    ]
)
