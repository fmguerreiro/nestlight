// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Nestlight",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "nestlight", targets: ["Nestlight"])],
    targets: [
        .executableTarget(name: "Nestlight"),
        .testTarget(name: "NestlightTests", dependencies: ["Nestlight"]),
    ]
)
