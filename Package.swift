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
        .executable(name: "sunset", targets: ["SunsetControlTool"])
    ],
    dependencies: [
        .package(url: "https://github.com/g-cqd/Obfuscation.git", revision: "cae0d1dffde321b945399930abf1e748b86e3780"),
        .package(url: "https://github.com/g-cqd/Aemi.git", revision: "5e703037a59e4cc3bb4c9fbe3da135092bb9e4e5"),
        .package(url: "https://github.com/g-cqd/TerminalKit.git", revision: "3dc1332f352883f105ff8e754fd74fe36b453a84"),
        .package(
            url: "https://github.com/g-cqd/AemiMarkdown.git",
            revision: "68806fc4f624cf4c3730b0e494cf76a3bd90124c"
        ),
        .package(url: "https://github.com/g-cqd/AemiJSON.git", revision: "7c6557c35e9597ffeb47c23ca66054ca2d3fd1e7"),
        .package(
            url: "https://github.com/g-cqd/AemiMCP.git",
            revision: "a2aca017aaca1be6b40d7ba6e47aef3b599ebc0b",
            traits: []
        ),
        .package(url: "https://github.com/g-cqd/AemiRegex.git", revision: "c8ceb2a773b212d49fd97701f995ee05c39c5034"),
        .package(url: "https://github.com/g-cqd/AemiCSV.git", revision: "2673343e404b88b0e6221ef88d9aacfc10851a82"),
        .package(
            url: "https://github.com/g-cqd/AemiFX.git",
            revision: "0df3b27f618afce3ed44024bae4cb322a97c10ed"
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
        module(
            "SunsetRender",
            ["SunsetCore", "CSunsetKernels", .product(name: "AemiKernels", package: "Aemi")],
            settings: workSettings
        ),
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
                "SunsetRuntime", .product(name: "AemiIO", package: "Aemi"),
                .product(name: "AemiMCP", package: "AemiMCP"),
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
                "SunsetStorage", "SunsetRuntime",
                .product(name: "AemiArgon2", package: "Aemi"),
                .product(name: "AemiDigest", package: "Aemi"),
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiKernels", package: "Aemi"),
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
        tests("SunsetImportTests", ["SunsetImport", "SunsetPane", .product(name: "AemiJSON", package: "AemiJSON")]),
        module("SunsetHelp", []),
        module(
            "SunsetShellModel",
            [
                "SunsetRuntime", "SunsetPane", "SunsetMetrics", "SunsetHelp",
                .product(name: "AemiColor", package: "Aemi"), .product(name: "AemiText", package: "Aemi")
            ]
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
        module(
            "SunsetHost",
            [
                "SunsetRuntime", "SunsetCore", "SunsetConfig", "SunsetMetrics",
                .product(name: "AemiKernels", package: "Aemi")
            ]
        ),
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
