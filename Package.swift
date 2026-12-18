// swift-tools-version: 5.9
// LiquidGlassKit — an iOS 26-style Liquid Glass look for iOS 16+, public API only.

import PackageDescription

let package = Package(
    name: "LiquidGlassKit",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "LiquidGlassKit", targets: ["LiquidGlassKit"])
    ],
    targets: [
        .target(name: "LiquidGlassKit"),
        .testTarget(name: "LiquidGlassKitTests", dependencies: ["LiquidGlassKit"])
    ]
)
