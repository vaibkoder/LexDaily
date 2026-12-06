// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LexCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "LexCore", targets: ["LexCore"])],
    dependencies: [
        // v5.0.0 keeps FSRS.init/next internal and lacks FSRS-6; main@4fbaf20 exposes them (checked 2026-09-26).
        .package(url: "https://github.com/open-spaced-repetition/swift-fsrs.git", revision: "4fbaf20184d62f82a9f44f343337c61a2c5483e9"),
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.20"),
    ],
    targets: [
        .target(
            name: "LexCore",
            dependencies: [
                .product(name: "FSRS", package: "swift-fsrs"),
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "LexCoreTests",
            dependencies: ["LexCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
