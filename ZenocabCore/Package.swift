// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZenocabCore",
    platforms: [.iOS(.v14), .macOS(.v13)],
    products: [
        .library(name: "ZenocabCore", targets: ["ZenocabCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.22.0")
    ],
    targets: [
        .target(name: "ZenocabCore", dependencies: [.product(name: "GRDB", package: "GRDB.swift")]),
        .testTarget(name: "ZenocabCoreTests", dependencies: ["ZenocabCore"])
    ]
)
