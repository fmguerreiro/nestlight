// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RiceMenu",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "rice-menu", targets: ["RiceMenu"])],
    targets: [
        .executableTarget(name: "RiceMenu"),
        .testTarget(name: "RiceMenuTests", dependencies: ["RiceMenu"]),
    ]
)
