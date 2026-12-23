// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Huefold",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "HuefoldCore"),
        .executableTarget(name: "Huefold", dependencies: ["HuefoldCore"]),
        .testTarget(name: "HuefoldCoreTests", dependencies: ["HuefoldCore"]),
    ]
)
