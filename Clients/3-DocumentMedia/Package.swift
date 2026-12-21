// swift-tools-version: 6.1
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// The Botanical Watercolor edition and the optional icon and ornament catalogs registered as
// offline providers of Swift-Styles DocumentMedia. Swift-Styles is pinned to DocumentMedia contract
// version 1 (18fa8ce).
let package = Package(
    name: "DocumentMediaInterop",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-Illustrations", path: "../.."),
        .package(
            url: "https://github.com/ThorFuchs/Swift-Styles.git",
            revision: "18fa8cec691300d80b9268a5207e73cfe596c7b1"),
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
                .product(name: "TablerIcons", package: "Swift-Illustrations"),
                .product(name: "VectorOrnaments", package: "Swift-Illustrations"),
                .product(name: "DocumentMedia", package: "Swift-Styles"),
            ]),
    ],
    swiftLanguageModes: [.v6]
)
