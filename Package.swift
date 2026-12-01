// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TikTikTik",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "TikTikTik", path: "Sources/TikTikTik"),
    ]
)
