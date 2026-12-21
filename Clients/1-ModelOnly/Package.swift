// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A model client: the catalog library only, no image data.
let package = Package(
    name: "ModelOnly",
    platforms: [.macOS(.v13), .iOS(.v16)],
    dependencies: [.package(name: "Swift-Illustrations", path: "../..")],
    targets: [
        .target(
            name: "ModelOnly", dependencies: [.product(name: "IllustrationCatalog", package: "Swift-Illustrations")]),
        .testTarget(name: "ModelOnlyTests", dependencies: ["ModelOnly"]),
    ],
    swiftLanguageModes: [.v6]
)
