// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Stiff",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "StiffCore"),
        .executableTarget(name: "Stiff", dependencies: ["StiffCore"]),
        .testTarget(name: "StiffCoreTests", dependencies: ["StiffCore"]),
    ]
)
