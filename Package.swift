// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacHost",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "MacHost"),
        .testTarget(name: "MacHostTests", dependencies: ["MacHost"]),
    ]
)
