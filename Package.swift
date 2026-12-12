// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "arautils",
    platforms: [.macOS("26.0")],
    targets: [
        // Shared, pure
        .target(name: "AraCore"),
        // Shared design tokens and HUD building blocks
        .target(name: "AraDesign", dependencies: ["AraCore"]),
        // Shared macOS adapters: hotkeys, modifier watching, permissions, private symbols
        .target(name: "AraPlatform", dependencies: ["AraCore"]),

        // Window switcher
        .target(name: "SwitcherCore", dependencies: ["AraCore"]),
        .target(name: "SwitcherPlatform", dependencies: ["SwitcherCore", "AraPlatform", "AraCore"]),
        .target(name: "SwitcherUI", dependencies: ["SwitcherCore", "AraDesign", "AraCore"]),

        .executableTarget(
            name: "AraUtils",
            dependencies: ["AraCore", "AraDesign", "AraPlatform", "SwitcherCore", "SwitcherPlatform", "SwitcherUI"]
        ),

        .testTarget(name: "AraCoreTests", dependencies: ["AraCore"]),
        .testTarget(name: "SwitcherCoreTests", dependencies: ["SwitcherCore", "AraCore"]),
        .testTarget(name: "AraUtilsTests", dependencies: ["AraUtils", "SwitcherCore", "AraCore"]),
        .testTarget(name: "SwitcherUITests", dependencies: ["SwitcherUI", "SwitcherCore"]),
    ],
    swiftLanguageModes: [.v6]
)
