// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Independently versioned illustration series, editions and variants for documents.
//
// IllustrationCatalog holds the edition manifests and the model, without image data.
// Each edition's media are a separate product, so a client links only the series it shows.
// Tools/sync_editions.py writes the media targets and checks this list against
// Tools/editions.json.
let mediaEditions = [
    "AlpineReverie", "ArtNouveauSeasons", "BotanicalWatercolor", "CelestialNocturne",
    "GentleWildlife", "JapaneseSeasons", "MediterraneanLight", "NordicLight",
    "OldAppleTree", "PolarLights", "SeasonalHarvest", "TwelveFacesOfFuji",
    "WoodlandBrook", "WoodlandWhispers", "ZodiacCelestialFigures", "ZodiacStarlight",
    "YellowRiverSolarTerms", "YellowRiverMonths",
]

let package = Package(
    name: "Swift-Illustrations",
    platforms: [.macOS(.v13), .iOS(.v16), .tvOS(.v16), .watchOS(.v9), .visionOS(.v1)],
    products: [.library(name: "IllustrationCatalog", targets: ["IllustrationCatalog"])]
        + mediaEditions.map { .library(name: $0, targets: [$0]) },
    targets: [
        .target(name: "IllustrationCatalog", resources: [.copy("Catalog")]),
        .testTarget(name: "IllustrationCatalogTests", dependencies: ["IllustrationCatalog"]),
        .testTarget(
            name: "EditionMediaTests",
            dependencies: ["IllustrationCatalog"] + mediaEditions.map { .target(name: $0) }),
    ]
        + mediaEditions.map { .target(name: $0, dependencies: ["IllustrationCatalog"], resources: [.copy("Media")]) },
    swiftLanguageModes: [.v6]
)
