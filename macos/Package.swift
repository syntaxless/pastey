// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "Pastey",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(name: "Pastey", path: "Sources/Pastey")
    ]
)
