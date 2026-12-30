// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Wield",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1"),
    ],
    targets: [
        .target(name: "WieldCore"),
        .executableTarget(
            name: "Wield",
            dependencies: ["WieldCore", .product(name: "Sparkle", package: "Sparkle")],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .executableTarget(name: "WieldBench", dependencies: ["WieldCore"]),
        .executableTarget(name: "WieldE2E", dependencies: ["WieldCore"]),
        .executableTarget(name: "WieldFixture"),
        .testTarget(name: "WieldCoreTests", dependencies: ["WieldCore"]),
    ]
)
