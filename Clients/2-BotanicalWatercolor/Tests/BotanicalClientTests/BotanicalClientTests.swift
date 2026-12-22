// SPDX-License-Identifier: Apache-2.0
// Runs against the real Botanical Watercolor files.
import BotanicalClient
import Foundation
import Testing

let ids = (1...12).map { String(format: "art.seasonal-header.botanical-watercolor.%02d", $0) }

/// A writable copy of the installed media, so a test can change a file.
func mediaCopy() throws -> DirectoryMedia {
    let target = FileManager.default.temporaryDirectory.appendingPathComponent("botanical-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: BotanicalWatercolor.directory, to: target)
    return DirectoryMedia(BotanicalWatercolor.key, directory: target)
}

@Test func withoutReviewModeTheHostRunsWithAnEmptyOffer() throws {
    let host = try BotanicalHost()
    #expect(host.library.motifs(in: BotanicalWatercolor.key, policy: host.policy).isEmpty)
    #expect(throws: SelectionError.self) { try host.choose(ids[0]) }
    // A document saved by a review build keeps its reference; the installed file is not shown.
    let stored = try BotanicalHost(policy: .includingCandidates).choose(ids[0])
    let resolved = host.open(stored)
    #expect(resolved.availability == .candidate && resolved.data == nil && resolved.reference == stored)
}

@Test func everyFileOfTheEditionIsVerifiedOffline() throws {
    let host = try BotanicalHost(policy: .includingCandidates)
    let edition = try #require(host.library.edition(BotanicalWatercolor.key))
    let check = edition.check(BotanicalWatercolor.media)
    #expect(check.problems.isEmpty, "\(check.problems.keys.sorted())")
    #expect(check.verified.count == 13)
}

@Test func offlineSelectionShowsTheChosenBytes() throws {
    let host = try BotanicalHost(policy: .includingCandidates)
    for id in ids {
        let reference = try host.choose(id)
        let resolved = host.open(reference)
        #expect(resolved.availability == .available, "\(id)")
        #expect(resolved.data.map(illustrationSHA256) == reference.sha256)
        #expect(resolved.data.flatMap(ImageHeader.read)?.widthPx == 2172)
    }
    #expect(host.library.edition(BotanicalWatercolor.key)?.previews.allSatisfy { !$0.selectable } == true)
}

@Test func aMissingVariantStaysVisible() throws {
    let host = try BotanicalHost(policy: .includingCandidates)
    #expect(throws: SelectionError.self) { try host.choose(ids[0], variant: "square") }
    let stored = IllustrationReference(
        series: BotanicalWatercolor.key.series, edition: "1.0.0", motif: ids[0], variant: "square")
    let resolved = host.open(stored)
    #expect(resolved.availability == .variantMissing("square") && resolved.reference == stored)
}

@Test func aChangedFileIsRefused() throws {
    let copy = try mediaCopy()
    let host = try BotanicalHost(media: copy, policy: .includingCandidates)
    let reference = try host.choose(ids[2])
    #expect(host.open(reference).availability == .available)
    let url = copy.directory.appendingPathComponent("images/03-march.jpg")
    var bytes = try Data(contentsOf: url)
    bytes[bytes.count / 2] ^= 0x01
    try bytes.write(to: url)
    #expect(host.open(reference).availability == .fileChanged("images/03-march.jpg"))
    #expect(host.open(reference).data == nil)
    try FileManager.default.removeItem(at: url)
    #expect(host.open(reference).availability == .fileMissing("images/03-march.jpg"))
}

@Test func aDuplicateIDIsRejected() throws {
    let edition = try #require(try IllustrationLibrary.bundled().edition(BotanicalWatercolor.key))
    var duplicate = edition
    duplicate.motifs[11].id = duplicate.motifs[0].id
    #expect(throws: CatalogError.duplicateID(ids[0])) { try IllustrationLibrary([duplicate]) }
    #expect(throws: CatalogError.duplicateID("\(BotanicalWatercolor.key)")) {
        try IllustrationLibrary([edition, edition])
    }
    var foreign = edition
    foreign.series.id = "art.seasonal-header.copy"
    #expect(throws: CatalogError.duplicateID(ids[0])) { try IllustrationLibrary([edition, foreign]) }
}

struct Page: Codable, Equatable {
    var heading: String
    var header: IllustrationReference?
}

@Test func reopeningWithTheSameRevisionShowsTheSameFiles() throws {
    let host = try BotanicalHost(policy: .includingCandidates)
    let pages = [
        Page(heading: "Januar", header: try host.choose(ids[0])),
        Page(
            heading: "Gelöscht",
            header: IllustrationReference(
                series: BotanicalWatercolor.key.series, edition: "1.0.0",
                motif: "art.seasonal-header.botanical-watercolor.13")),
        Page(
            heading: "Später",
            header: IllustrationReference(series: BotanicalWatercolor.key.series, edition: "1.1.0", motif: ids[5])),
        Page(heading: "Ohne Bild", header: nil),
    ]
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode(pages)

    let reopenedHost = try BotanicalHost(policy: .includingCandidates)
    let reopened = try JSONDecoder().decode([Page].self, from: saved)
    #expect(reopened == pages)
    let before = pages.compactMap(\.header).map(host.open)
    let after = reopened.compactMap(\.header).map(reopenedHost.open)
    #expect(after == before)
    #expect(after.map(\.availability) == [.available, .motifMissing, .editionMissing])
    let savedAgain = try encoder.encode(reopened)
    #expect(savedAgain == saved, "missing IDs are written back unchanged")
}

@Test func theEditionCanServeAsDocumentMediaProvider() throws {
    let copy = try mediaCopy()
    let edition = try #require(try IllustrationLibrary.bundled().edition(BotanicalWatercolor.key))
    let manifest = try DocumentMediaManifest.data(for: edition, policy: .includingCandidates)
    try manifest.write(to: copy.directory.appendingPathComponent(DocumentMediaManifest.fileName))
    struct Probe: Decodable {
        struct Item: Decodable {
            struct Variant: Decodable {
                var file: String
                var sha256: String
            }
            var id: String
            var variants: [Variant]
        }
        var provider: String
        var revision: String
        var items: [Item]
    }
    let probe = try JSONDecoder().decode(Probe.self, from: manifest)
    #expect(probe.provider == BotanicalWatercolor.key.series && probe.revision == "1.0.0")
    for item in probe.items {
        let variant = try #require(item.variants.first)
        let data = try #require(copy.bytes(at: variant.file))
        #expect(illustrationSHA256(data) == variant.sha256)
    }
}
