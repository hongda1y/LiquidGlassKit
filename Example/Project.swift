// Project.swift — the LiquidGlassKit example app. `tuist generate --path Example` rebuilds the
// Xcode project from this; the generated project is checked in so the app opens without Tuist.

import ProjectDescription

let project = Project(
    name: "LiquidGlassKitExample",
    // Nothing generated outside the checked-in files, so the project opens and builds without Tuist.
    options: .options(
        automaticSchemesOptions: .enabled(),
        disableBundleAccessors: true,
        disableSynthesizedResourceAccessors: true
    ),
    packages: [
        .local(path: "..")
    ],
    settings: .settings(base: [
        "SWIFT_VERSION": "5.0",
        "DEVELOPMENT_TEAM": "",
        "CODE_SIGN_STYLE": "Automatic",
        "TARGETED_DEVICE_FAMILY": "1,2"
    ]),
    targets: [
        .target(
            name: "LiquidGlassKitExample",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "dev.liquidglasskit.example",
            deploymentTargets: .iOS("16.0"),
            infoPlist: .file(path: "LiquidGlassKitExample/Resources/Info.plist"),
            sources: ["LiquidGlassKitExample/Sources/**"],
            resources: ["LiquidGlassKitExample/Resources/Assets.xcassets"],
            dependencies: [
                .package(product: "LiquidGlassKit")
            ]
        )
    ]
)
