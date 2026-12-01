// swift-tools-version: 6.4
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("StrictMemorySafety"),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error)
]

let optimized = Context.environment["SUNSET_UNOPTIMIZED"] == nil
let workSettings: [SwiftSetting] =
    strictSettings + (optimized ? [.unsafeFlags(["-O"], .when(configuration: .debug))] : [])
let workCSettings: [CSetting] = optimized ? [.unsafeFlags(["-O2"], .when(configuration: .debug))] : []

func module(_ name: String, _ dependencies: [Target.Dependency], settings: [SwiftSetting] = strictSettings) -> Target {
    .target(name: name, dependencies: dependencies, path: "Sources/\(name)", swiftSettings: settings)
}

func tests(_ name: String, _ deps: [Target.Dependency], settings: [SwiftSetting] = strictSettings) -> Target {
    .testTarget(name: name, dependencies: deps, path: "Tests/\(name)", resources: files[name], swiftSettings: settings)
}
/// The files a test target reads, beside its tests with their provenance (copied whole; `Bundle.module` finds them).
let files: [String: [Resource]] = [
    "SunsetHostTests": [.copy("Fixtures")], "SunsetCredentialsTests": [.copy("Fixtures")]
]

let package = Package(
    name: "Sunset",
    platforms: [.macOS(.v26)],
    products: [
        "SunsetCore", "SunsetHost", "SunsetPane", "SunsetShell", "SunsetTerminal", "SunsetWeb", "SunsetConfig",
        "SunsetStorage", "SunsetDocuments", "SunsetQuickLookKit", "SunsetPrivate", "SunsetRender", "SunsetRenderMac",
        "SunsetRenderMetal", "SunsetCredentials", "SunsetControl"
    ]
    .map { Product.library(name: $0, targets: [$0]) } + [
        .executable(name: "sunset-run", targets: ["SunsetRun"]),
        .executable(name: "sunset-app", targets: ["SunsetAppMain"]),
        .library(name: "SunsetAppLibrary", targets: ["SunsetApp"]),
        .executable(name: "sunset-render", targets: ["SunsetRenderTool"]),
        .executable(name: "Sunset", targets: ["SunsetControlTool"])
    ],
    dependencies: [
        .package(url: "https://github.com/g-cqd/Obfuscation.git", revision: "753af44cd26fa07dfc83f2dfa781fb0ad2fd07f7"),
        .package(url: "https://github.com/g-cqd/Aemi.git", revision: "3fe29ff30e77d8e0e98e6ff45b72f46a21673220"),
        .package(url: "https://github.com/g-cqd/TerminalKit.git", revision: "059926b0b5445020bc64ee314da0b2d929caaba9"),
        .package(
            url: "https://github.com/g-cqd/AemiMarkdown.git",
            revision: "9a5d736fd9ab75af20e3ba123f51a42502492c52"
        ),
        .package(url: "https://github.com/g-cqd/AemiJSON.git", revision: "9e446f742b2c449e62fe2bb34121c42ab9b008a5"),
        .package(
            url: "https://github.com/g-cqd/AemiMCP.git",
            revision: "9cd54c16ff016e73fac8d1eb266edde847b36c4c",
            traits: []
        ),
        .package(url: "https://github.com/g-cqd/AemiRegex.git", revision: "04d19c031608ad97e18b0ee0011b055cb735312c"),
        .package(url: "https://github.com/g-cqd/AemiCSV.git", revision: "e457375596d1950e9f1fae9146dd2f990d25f20b"),
        .package(
            url: "https://github.com/g-cqd/AemiFX.git",
            revision: "58a70085ff3837e59563d63310ed8d979288ba9a"
        )
    ],
    targets: [
        .target(
            name: "SunsetCore",
            dependencies: [
                .product(name: "TerminalKitText", package: "TerminalKit"),
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiRegex", package: "AemiRegex"),
                "CSunsetKernels"
            ],
            path: "Sources/SunsetCore",
            swiftSettings: workSettings
        ),
        .target(
            name: "CSunsetKernels",
            path: "Sources/CSunsetKernels",
            cSettings: workCSettings
        ),
        module("SunsetRender", ["SunsetCore", "CSunsetKernels"], settings: workSettings),
        tests(
            "SunsetRuntimeTests",
            ["SunsetRuntime", .product(name: "AemiTestKit", package: "Aemi")]
        ),
        tests(
            "SunsetRenderTests",
            ["SunsetTestSupport", .product(name: "AemiTestKit", package: "Aemi"), "SunsetRender", "SunsetCore"],
            settings: workSettings
        ),
        module("SunsetRenderMac", ["SunsetRuntime", "SunsetRender"], settings: workSettings),
        module("SunsetRenderMetal", ["SunsetRuntime", "SunsetRender", "SunsetRenderMac"]),
        tests(
            "SunsetRenderMetalTests",
            ["SunsetTestSupport", "SunsetRenderMetal", "SunsetRenderMac", "SunsetRender", "SunsetCore"]
        ),
        tests(
            "SunsetRenderMacTests",
            [
                "SunsetTestSupport", .product(name: "AemiTestKit", package: "Aemi"), "SunsetRenderMac", "SunsetRender",
                "SunsetCore"
            ]
        ),
        .executableTarget(
            name: "SunsetAppMain",
            dependencies: ["SunsetApp"],
            path: "Sources/SunsetAppMain",
            swiftSettings: strictSettings
        ),
        module(
            "SunsetApp",
            [
                "SunsetRuntime", "SunsetAppCore", "SunsetHelp", "SunsetConfig", "SunsetCore", "SunsetHost",
                "SunsetPane",
                "SunsetPrivate", "SunsetRender", "SunsetStorage", "SunsetDocuments", "SunsetRenderMac",
                "SunsetRenderMetal", "SunsetShell", "SunsetShellBridge", "SunsetTerminal", "SunsetWeb",
                "SunsetMarkdown", "SunsetMetrics", "SunsetImport", "SunsetCredentials", "SunsetSiteData",
                "SunsetUpdate", "SunsetControl", .product(name: "AemiFX", package: "AemiFX"),
                .product(name: "MarkdownLookKit", package: "AemiMarkdown"),
                .product(name: "AemiJSON", package: "AemiJSON")
            ]
        ),
        module(
            "SunsetControl",
            [
                "SunsetRuntime", .product(name: "AemiMCP", package: "AemiMCP"),
                .product(name: "AemiJSONCore", package: "AemiJSON")
            ]
        ),
        tests("SunsetControlTests", ["SunsetControl"]),
        .executableTarget(
            name: "SunsetControlTool",
            dependencies: ["SunsetControl"],
            path: "Sources/SunsetControlTool",
            swiftSettings: strictSettings
        ),
        .executableTarget(
            name: "SunsetRenderTool",
            dependencies: ["SunsetCore", "SunsetHost", "SunsetRender", "SunsetRenderMac"],
            path: "Sources/SunsetRenderTool",
            swiftSettings: strictSettings
        ),
        .target(
            name: "SunsetTestSupport",
            dependencies: ["SunsetRuntime", .product(name: "AemiTestKit", package: "Aemi")],
            path: "Tests/SunsetTestSupport",
            swiftSettings: strictSettings
        ),
        module("SunsetRuntime", [.product(name: "AemiRuntime", package: "Aemi")]),
        module("SunsetMetrics", []),
        .target(
            name: "SunsetQuickLookKit",
            dependencies: [.product(name: "MarkdownLookKit", package: "AemiMarkdown")],
            path: "Sources/SunsetQuickLookKit"
        ),
        .target(
            name: "SunsetDocuments",
            dependencies: [
                "SunsetRuntime",
                "SunsetStorage", "SunsetHost", .product(name: "MarkdownLookKit", package: "AemiMarkdown"),
                .product(name: "AemiMarkdown", package: "AemiMarkdown"),
                .product(name: "AemiIO", package: "Aemi"), .product(name: "AemiJSONCore", package: "AemiJSON")
            ],
            path: "Sources/SunsetDocuments",
            swiftSettings: strictSettings
        ),
        tests(
            "SunsetDocumentsTests",
            [
                "SunsetDocuments", "SunsetStorage", "SunsetTestSupport",
                .product(name: "MarkdownLookKit", package: "AemiMarkdown"),
                .product(name: "AemiTestKit", package: "Aemi")
            ]
        ),
        module(
            "SunsetStorage",
            [
                "SunsetRuntime", .product(name: "AemiIO", package: "Aemi"),
                .product(name: "AemiJSON", package: "AemiJSON")
            ]
        ),
        tests("SunsetStorageTests", ["SunsetTestSupport", "SunsetStorage"]),
        module(
            "SunsetCredentials",
            [
                "SunsetStorage", "SunsetRuntime", .product(name: "AemiArgon2", package: "Aemi"),
                .product(name: "CSV", package: "AemiCSV"), .product(name: "AemiJSONCore", package: "AemiJSON")
            ]
        ),
        tests(
            "SunsetCredentialsTests",
            [
                "SunsetCredentials", "SunsetStorage", "SunsetTestSupport", "SunsetRuntime",
                .product(name: "AemiTestKit", package: "Aemi"), .product(name: "AemiJSON", package: "AemiJSON")
            ]
        ),
        module("SunsetConfig", [.product(name: "AemiJSONCore", package: "AemiJSON"), "SunsetMetrics"]),
        tests(
            "SunsetConfigTests",
            ["SunsetTestSupport", "SunsetConfig", "SunsetMetrics", .product(name: "AemiColor", package: "Aemi")]
        ),
        .target(
            name: "SunsetPrivate",
            dependencies: ["SunsetRuntime", .product(name: "Obfuscation", package: "Obfuscation")],
            path: "Sources/SunsetPrivate",
            swiftSettings: strictSettings
        ),
        tests("SunsetPrivateTests", ["SunsetTestSupport", "SunsetPrivate"]),
        module("SunsetPane", [.product(name: "AemiJSON", package: "AemiJSON")]),
        tests("SunsetPaneTests", ["SunsetTestSupport", "SunsetPane"]),
        module("SunsetImport", ["SunsetPane", .product(name: "AemiJSON", package: "AemiJSON")]),
        tests("SunsetImportTests", ["SunsetImport", "SunsetPane"]),
        module("SunsetHelp", []),
        module(
            "SunsetShellModel",
            ["SunsetRuntime", "SunsetPane", "SunsetMetrics", "SunsetHelp", .product(name: "AemiColor", package: "Aemi")]
        ),
        module(
            "SunsetShell",
            [
                "SunsetShellModel", "SunsetRuntime", "SunsetPane", "SunsetMetrics", "SunsetHelp",
                .product(name: "AemiColor", package: "Aemi"),
                .product(name: "AemiFX", package: "AemiFX")
            ]
        ),
        tests(
            "SunsetShellTests",
            [
                "SunsetTestSupport", "SunsetShell", "SunsetShellModel", "SunsetPane", "SunsetMetrics", "SunsetHelp",
                "SunsetConfig", .product(name: "AemiTestKit", package: "Aemi")
            ]
        ),
        module(
            "SunsetTerminalModel",
            [
                "SunsetRuntime", "SunsetConfig", "SunsetCore", "SunsetHost", "SunsetPane", "SunsetRender",
                "SunsetRenderMac", "SunsetRenderMetal", "SunsetShellModel"
            ]
        ),
        module(
            "SunsetTerminal",
            [
                "SunsetTerminalModel", "SunsetRuntime", "SunsetConfig", "SunsetCore", "SunsetHost", "SunsetPane",
                "SunsetRender", "SunsetRenderMac", "SunsetRenderMetal", "SunsetShell", "SunsetMetrics"
            ]
        ),
        module(
            "SunsetMarkdown",
            [
                "SunsetRuntime", "SunsetPane", "SunsetShell", "SunsetDocuments", "SunsetMetrics",
                .product(name: "MarkdownLookKit", package: "AemiMarkdown")
            ]
        ),
        tests(
            "SunsetMarkdownTests",
            [
                "SunsetTestSupport",
                "SunsetMarkdown", "SunsetPane", "SunsetShell", "SunsetDocuments",
                .product(name: "MarkdownLookKit", package: "AemiMarkdown"),
                .product(name: "AemiTestKit", package: "Aemi")
            ]
        ),
        module(
            "SunsetWebModel",
            [
                "SunsetRuntime", "SunsetPane", "SunsetShellModel", "SunsetStorage",
                .product(name: "AemiJSON", package: "AemiJSON")
            ]
        ),
        .target(
            name: "SunsetSiteData",
            dependencies: [.product(name: "AemiJSON", package: "AemiJSON")],
            path: "Sources/SunsetSiteData",
            resources: [.copy("Resources")],
            swiftSettings: strictSettings
        ),
        tests("SunsetSiteDataTests", ["SunsetSiteData"]),
        module("SunsetUpdate", [.product(name: "AemiJSON", package: "AemiJSON")]),
        tests("SunsetUpdateTests", ["SunsetUpdate"]),
        .executableTarget(
            name: "SunsetDeltaTool",
            dependencies: ["SunsetUpdate", .product(name: "AemiJSON", package: "AemiJSON")],
            path: "Sources/SunsetDeltaTool",
            swiftSettings: strictSettings
        ),
        module(
            "SunsetWeb",
            [
                "SunsetWebModel", "SunsetRuntime", "SunsetPane", "SunsetShell", "SunsetPrivate", "SunsetMetrics",
                "SunsetStorage", .product(name: "AemiFX", package: "AemiFX"),
                .product(name: "AemiJSON", package: "AemiJSON")
            ]
        ),
        tests(
            "SunsetWebTests",
            [
                "SunsetTestSupport", "SunsetWeb", "SunsetWebModel", "SunsetPane", "SunsetShell", "SunsetShellModel",
                "SunsetMetrics", "SunsetStorage", .product(name: "AemiTestKit", package: "Aemi")
            ]
        ),
        module(
            "SunsetAppCore",
            [
                "SunsetRuntime", "SunsetConfig", "SunsetPane", "SunsetWeb", "SunsetHost", "SunsetShellModel",
                "SunsetStorage", "SunsetDocuments", "SunsetWebModel", "SunsetCredentials"
            ]
        ),
        tests(
            "SunsetAppCoreTests",
            [
                "SunsetTestSupport", "SunsetAppCore", "SunsetConfig", "SunsetPane", "SunsetWeb", "SunsetHost",
                "SunsetShellModel", "SunsetStorage", "SunsetWebModel", "SunsetDocuments", "SunsetCredentials",
                "SunsetApp", .product(name: "AemiTestKit", package: "Aemi")
            ]
        ),
        module("SunsetShellBridge", ["SunsetShell", "SunsetConfig", "SunsetMetrics"]),
        tests(
            "SunsetShellBridgeTests",
            ["SunsetTestSupport", "SunsetShellBridge", "SunsetShell", "SunsetConfig", "SunsetMetrics"]
        ),
        module("SunsetHost", ["SunsetRuntime", "SunsetCore", "SunsetConfig", "SunsetMetrics"]),
        tests(
            "SunsetTerminalTests",
            ["SunsetTerminalModel", "SunsetCore", "SunsetRender", "SunsetConfig", "SunsetRuntime", "SunsetTestSupport"]
        ),
        .executableTarget(
            name: "SunsetRun",
            dependencies: ["SunsetCore", "SunsetHost"],
            path: "Sources/SunsetRun",
            swiftSettings: strictSettings
        ),
        tests(
            "SunsetHostTests",
            [
                "SunsetTestSupport", .product(name: "AemiTestKit", package: "Aemi"), "SunsetHost", "SunsetConfig",
                "SunsetMetrics"
            ]
        ),
        tests(
            "SunsetCoreTests",
            [
                "SunsetTestSupport", .product(name: "AemiTestKit", package: "Aemi"), "SunsetCore",
                .product(name: "TerminalKitCodecs", package: "TerminalKit")
            ]
        )
    ]
)
