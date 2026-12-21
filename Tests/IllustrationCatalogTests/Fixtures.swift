// SPDX-License-Identifier: Apache-2.0
// Synthetic fixtures: tiny image headers built in code. No third-party artwork in these tests.
import Foundation
import IllustrationCatalog

/// A minimal JPEG: SOI, optional ICC APP2, SOF0 with the given size, EOI. A tag byte keeps
/// fixtures with the same size distinct.
func syntheticJPEG(width: Int, height: Int, icc: Bool = true, tag: UInt8 = 0) -> Data {
    var bytes: [UInt8] = [0xFF, 0xD8]
    if icc {
        let body = Array("ICC_PROFILE".utf8) + [0, 1, 1, tag]
        bytes += [0xFF, 0xE2, UInt8((body.count + 2) >> 8), UInt8((body.count + 2) & 0xFF)] + body
    }
    bytes += [0xFF, 0xC0, 0x00, 0x11, 0x08, UInt8(height >> 8), UInt8(height & 0xFF), UInt8(width >> 8)]
    bytes += [UInt8(width & 0xFF), 0x03, 0x01, 0x11, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01]
    bytes += [0xFF, 0xD9]
    return Data(bytes)
}

func sha256Hex(_ data: Data) -> String { illustrationSHA256(data) }

struct FixtureEdition {
    let directory: URL
    let edition: Edition
    let media: DirectoryMedia
}

/// A two-motif edition with files on disk. Motif `b` has two variants.
func makeFixture(
    series: String = "test.series", version: String = "1.0.0", status: ReleaseStatus = .admitted,
    motifIDs: [String] = ["test.series.a", "test.series.b"]
) throws -> FixtureEdition {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("illustrations-\(UUID().uuidString)")
    try FileManager.default.createDirectory(
        at: directory.appendingPathComponent("images"), withIntermediateDirectories: true)
    var motifs: [Motif] = []
    var tag: UInt8 = 0
    func file(_ name: String, width: Int, height: Int) throws -> IllustrationFile {
        tag &+= 1
        let data = syntheticJPEG(width: width, height: height, tag: tag)
        try data.write(to: directory.appendingPathComponent("images/\(name).jpg"))
        return IllustrationFile(
            role: .delivery, path: "images/\(name).jpg", mediaType: "image/jpeg", widthPx: width,
            heightPx: height, byteCount: data.count, sha256: sha256Hex(data), colorProfile: "embedded-icc-srgb",
            evidence: .bytes, status: status)
    }
    for (index, id) in motifIDs.enumerated() {
        var variants = [Variant(name: "banner-3x1", files: [try file("\(index)-banner", width: 300, height: 100)])]
        if index == 1 {
            variants.append(Variant(name: "square", files: [try file("\(index)-square", width: 100, height: 100)]))
        }
        motifs.append(Motif(id: id, ordinal: index + 1, description: "Fixture \(index)", variants: variants))
    }
    let edition = Edition(
        series: Series(id: series, role: "test", name: "Test"), edition: version, status: status,
        rights: Rights(license: "CC0-1.0", review: status == .admitted ? "approved" : "pending"),
        provenance: Provenance(method: "synthetic test fixture", originalsDistributed: false),
        motifs: motifs)
    return FixtureEdition(
        directory: directory, edition: edition, media: DirectoryMedia(edition.key, directory: directory))
}
