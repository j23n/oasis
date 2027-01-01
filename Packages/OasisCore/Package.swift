// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "OasisCore",
    platforms: [.iOS(.v26), .macOS(.v26), .watchOS(.v26)],
    products: [.library(name: "OasisCore", targets: ["OasisCore"])],
    targets: [
        .target(name: "OasisCore", resources: [.copy("Bible"), .copy("DailyLight.txt")]),
        .testTarget(name: "OasisCoreTests", dependencies: ["OasisCore"]),
    ]
)
