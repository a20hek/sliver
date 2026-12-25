// swift-tools-version: 6.2
import PackageDescription

// For Xcode and `make test`. The app itself is put together by the Makefile.
let package = Package(
    name: "Sliver",
    platforms: [.macOS("27.0")],
    targets: [
        .executableTarget(name: "Sliver", swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "SliverTests", dependencies: ["Sliver"], swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
