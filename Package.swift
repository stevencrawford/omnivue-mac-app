// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OmnivueStatusBar",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "OmnivueStatusBarCore", targets: ["OmnivueStatusBarCore"]),
        .executable(name: "OmnivueStatusBar", targets: ["OmnivueStatusBar"])
    ],
    targets: [
        .target(
            name: "OmnivueStatusBarCore"
        ),
        .executableTarget(
            name: "OmnivueStatusBar",
            dependencies: ["OmnivueStatusBarCore"]
        ),
        .testTarget(
            name: "OmnivueStatusBarCoreTests",
            dependencies: ["OmnivueStatusBarCore"]
        )
    ]
)
