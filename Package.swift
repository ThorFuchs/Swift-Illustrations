// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Independently versioned illustration series, editions and variants for documents.
//
// IllustrationCatalog holds the edition manifests and the model, without image data.
// Each edition's media are a separate product, so a client links only the series it shows.
let package = Package(
    name: "Swift-Illustrations",
    platforms: [.macOS(.v13), .iOS(.v16), .tvOS(.v16), .watchOS(.v9), .visionOS(.v1)],
    products: [
        .library(name: "IllustrationCatalog", targets: ["IllustrationCatalog"]),
        .library(name: "BotanicalWatercolor", targets: ["BotanicalWatercolor"]),
    ],
    targets: [
        .target(name: "IllustrationCatalog", resources: [.copy("Catalog")]),
        .target(name: "BotanicalWatercolor", dependencies: ["IllustrationCatalog"], resources: [.copy("Media")]),
        .testTarget(name: "IllustrationCatalogTests", dependencies: ["IllustrationCatalog"]),
    ],
    swiftLanguageModes: [.v6]
)
