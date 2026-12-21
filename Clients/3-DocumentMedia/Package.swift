// swift-tools-version: 6.1
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// The Botanical Watercolor edition registered as an offline provider of Swift-Styles
// DocumentMedia. Swift-Styles is pinned to the revision that introduced the provider format.
let package = Package(
    name: "DocumentMediaInterop",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-Illustrations", path: "../.."),
        .package(
            url: "https://github.com/ThorFuchs/Swift-Styles.git",
            revision: "44bff36ce5a94d65b93cd2ccc84f9ced8907da44"),
    ],
    targets: [
        .target(
            name: "IllustrationDocumentMedia",
            dependencies: [
                .product(name: "IllustrationCatalog", package: "Swift-Illustrations"),
                .product(name: "DocumentMedia", package: "Swift-Styles"),
            ]),
        .testTarget(
            name: "DocumentMediaInteropTests",
            dependencies: [
                "IllustrationDocumentMedia",
                .product(name: "IllustrationCatalog", package: "Swift-Illustrations"),
                .product(name: "BotanicalWatercolor", package: "Swift-Illustrations"),
                .product(name: "DocumentMedia", package: "Swift-Styles"),
            ]),
    ],
    swiftLanguageModes: [.v6]
)
