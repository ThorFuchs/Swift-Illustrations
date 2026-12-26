// swift-tools-version: 6.2
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Loads editions with Swift-Styles' ResourceDelivery instead of linking them. Before 1.0 a minor
// version of Swift-Styles may break its API, so the range ends at the next one; Package.resolved
// records the tested version. The root package stays independent of Swift-Styles.
let package = Package(
    name: "ResourceDeliveryClient",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Illustrations", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Styles.git", .upToNextMinor(from: "0.12.0")),
    ],
    targets: [
        .executableTarget(
            name: "illustration-delivery",
            dependencies: [
                .product(name: "IllustrationCatalog", package: "Swift-Illustrations"),
                .product(name: "ResourceDelivery", package: "Swift-Styles"),
            ])
    ],
    swiftLanguageModes: [.v6]
)
