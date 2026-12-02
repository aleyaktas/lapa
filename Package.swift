// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Lapa",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Lapa", path: "Sources/Lapa")
    ]
)
