// swift-tools-version:5.8
import PackageDescription

let package = Package(
    name: "SygnalistCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "SygnalistCore", targets: ["SygnalistCore"])],
    targets: [
        .target(name: "SygnalistCore"),
        .executableTarget(name: "corecheck", dependencies: ["SygnalistCore"]),
    ]
)
