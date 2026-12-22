// swift-tools-version: 6.1
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// The Botanical Watercolor edition and the optional icon and ornament catalogs registered as
// offline providers of Swift-Styles DocumentMedia (contract version 1). Swift-Styles has no tag yet, so
// the client pins the merged main commit 0943f07 (Swift-Color 0.2.0). Replace it with a version
// range once a tag exists. The root package stays independent of Swift-Styles.
let package = Package(
    name: "DocumentMediaInterop",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-Illustrations", path: "../.."),
        .package(
            url: "https://github.com/ThorFuchs/Swift-Styles.git",
            revision: "0943f077de7a445ade621cc8d240355e854bcd0a"),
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
