// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClickApp",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ClickCore"),
        .executableTarget(name: "ClickApp", dependencies: ["ClickCore"]),
        .testTarget(name: "ClickCoreTests", dependencies: ["ClickCore"]),
    ]
)
