// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SwiftUIBenchMac",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "SwiftUIBenchMac"
        ),
    ]
)
