// swift-tools-version: 6.1
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// The Botanical Watercolor edition and the optional icon and ornament catalogs registered as
// offline providers of Swift-Styles DocumentMedia (contract version 1). Before 1.0
// a minor version of Swift-Styles may break its API, so the range ends at the next one;
// Package.resolved records the tested version. The root package stays independent of Swift-Styles.
let package = Package(
    name: "DocumentMediaInterop",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-Illustrations", path: "../.."),
        .package(
            url: "https://github.com/ThorFuchs/Swift-Styles.git",
            .upToNextMinor(from: "0.1.0")),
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
                .product(name: "YellowRiverMonths", package: "Swift-Illustrations"),
                .product(name: "DocumentMedia", package: "Swift-Styles"),
                .product(name: "DocumentStyles", package: "Swift-Styles"),
            ]),
    ],
    swiftLanguageModes: [.v6]
)
