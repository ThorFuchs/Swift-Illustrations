// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A client with exactly one series: the catalog plus the Botanical Watercolor media.
let package = Package(
    name: "BotanicalClient",
    platforms: [.macOS(.v13), .iOS(.v16)],
    dependencies: [.package(name: "Swift-Illustrations", path: "../..")],
    targets: [
        .target(
            name: "BotanicalClient",
            dependencies: [
                .product(name: "IllustrationCatalog", package: "Swift-Illustrations"),
                .product(name: "BotanicalWatercolor", package: "Swift-Illustrations"),
            ]),
        .executableTarget(name: "botanical-example", dependencies: ["BotanicalClient"]),
        .testTarget(name: "BotanicalClientTests", dependencies: ["BotanicalClient"]),
    ],
    swiftLanguageModes: [.v6]
)
