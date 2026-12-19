// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TunnelKing",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "TunnelKing", path: "Sources/TunnelKing")
    ]
)
