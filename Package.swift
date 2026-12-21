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

        // Screen capture
        .target(name: "CaptureCore", dependencies: ["AraCore"]),
        .target(name: "CapturePlatform", dependencies: ["CaptureCore", "AraPlatform", "AraCore"]),
        .target(name: "CaptureUI", dependencies: ["CaptureCore", "AraDesign", "AraCore"]),

        // Window layout
        .target(name: "LayoutCore", dependencies: ["AraCore"]),
        .target(name: "LayoutPlatform", dependencies: ["LayoutCore", "AraPlatform", "AraCore"]),

        // Gives macOS its shortcuts back if AraUtils ends without doing so
        .executableTarget(name: "arautils-guard", dependencies: ["AraCore", "AraPlatform"], path: "Sources/ShortcutGuard"),

        .executableTarget(
            name: "AraUtils",
            dependencies: ["AraCore", "AraDesign", "AraPlatform", "SwitcherCore", "SwitcherPlatform", "SwitcherUI", "CaptureCore", "CapturePlatform", "CaptureUI", "LayoutCore", "LayoutPlatform"]
        ),

        .testTarget(name: "AraCoreTests", dependencies: ["AraCore"]),
        .testTarget(name: "SwitcherCoreTests", dependencies: ["SwitcherCore", "AraCore"]),
        .testTarget(name: "AraUtilsTests", dependencies: ["AraUtils", "SwitcherCore", "CaptureCore", "LayoutCore", "AraPlatform", "AraCore"]),
        .testTarget(name: "SwitcherPlatformTests", dependencies: ["SwitcherPlatform", "SwitcherCore"]),
        .testTarget(name: "SwitcherUITests", dependencies: ["SwitcherUI", "SwitcherCore"]),
        .testTarget(name: "CaptureCoreTests", dependencies: ["CaptureCore", "AraCore"]),
        .testTarget(name: "CapturePlatformTests", dependencies: ["CapturePlatform", "CaptureCore"]),
        .testTarget(name: "LayoutCoreTests", dependencies: ["LayoutCore", "AraCore"]),
        .testTarget(name: "LayoutPlatformTests", dependencies: ["LayoutPlatform", "LayoutCore"]),
        .testTarget(name: "CaptureUITests", dependencies: ["CaptureUI", "CaptureCore"]),
    ],
    swiftLanguageModes: [.v6]
)
