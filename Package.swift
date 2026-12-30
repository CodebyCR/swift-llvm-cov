// swift-tools-version: 6.2

import PackageDescription

/// Settings for every target: Swift 6 mode with complete concurrency checking, strict memory safety and the
/// upcoming features that become the default in a later language mode. Warnings are errors.
/// No `unsafeFlags`: they would forbid using this package as a dependency.
let strictSettings: [SwiftSetting] = [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "swift-llvm-cov",
    // Linux needs no entry here; the minimum is only declared for Apple platforms.
    platforms: [.macOS(.v14)],
    products: [
        // The name makes it a subcommand: `swift llvm-cov` runs the `swift-llvm-cov` found in the PATH.
        .executable(name: "swift-llvm-cov", targets: ["swift-llvm-cov"]),
        .library(name: "SwiftLLVMCov", targets: ["SwiftLLVMCov"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0")
    ],
    targets: [
        .target(name: "SwiftLLVMCov", swiftSettings: strictSettings),
        .executableTarget(
            name: "swift-llvm-cov",
            dependencies: [
                "SwiftLLVMCov",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "SwiftLLVMCovTests",
            dependencies: ["SwiftLLVMCov"],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "CommandTests",
            dependencies: [
                "swift-llvm-cov",
                "SwiftLLVMCov",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            swiftSettings: strictSettings
        )
    ],
    swiftLanguageModes: [.v6]
)
