// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DockDock",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "DockDock", targets: ["DockDock"])],
    targets: [
        .executableTarget(name: "DockDock"),
        .testTarget(name: "DockDockTests", dependencies: ["DockDock"])
    ]
)
