// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NotchTap",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "NotchTap",
            path: "Sources/NotchTap"
        ),
    ]
)
