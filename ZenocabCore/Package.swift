// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZenocabCore",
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
