// SPDX-License-Identifier: Apache-2.0
// Botanical Watercolor through Swift-Styles DocumentMedia contract version 1.
import BotanicalWatercolor
import DocumentMedia
import Foundation
import IllustrationCatalog
import IllustrationDocumentMedia
import Testing

/// A writable copy of the bundled media with `media-provider.json`, registered in a registry.
func installed(admitting: Set<MediaStatus>) throws -> (registry: MediaRegistry, folder: URL, edition: Edition) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("provider-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: BotanicalWatercolor.directory, to: folder)
    let edition = try #require(try IllustrationLibrary.bundled().edition(BotanicalWatercolor.key))
    var registry = MediaRegistry.illustrations(admitting: admitting)
    try registry.register(edition, media: folder, policy: .includingCandidates)
    return (registry, folder, edition)
}

@Test func candidatesAreHiddenUntilTheHostAdmitsThem() throws {
    let production = try installed(admitting: [.admitted])
    let id = production.edition.motifs[0].id
    #expect(production.registry.search().isEmpty)
    #expect(production.registry.select(provider: BotanicalWatercolor.key.series, item: id) == nil)
    let stored = MediaReference(provider: BotanicalWatercolor.key.series, id: id, revision: "1.0.0")
    #expect(production.registry.resolve(stored).availability == .notAdmitted(.candidate))

    let review = try installed(admitting: [.admitted, .candidate])
    #expect(review.registry.search().count == 12)
    #expect(review.registry.search("snowdrops").map(\.item.id) == [id])
}

@Test func aSelectionPinsEditionAndDigestAndResolvesToTheSameBytes() throws {
    let (registry, folder, edition) = try installed(admitting: [.admitted, .candidate])
    let motif = edition.motifs[0]
    let selected = try #require(registry.select(provider: edition.series.id, item: motif.id))
    let delivery = try #require(motif.variant(nil)?.delivery)
    #expect(selected.revision == "1.0.0" && selected.resourceRevision == "1.0.0")
    #expect(selected.sha256 == delivery.sha256)
    #expect(selected.catalogRevision == "1.0.0+d9ffd41")

    let resolved = registry.resolve(selected)
    #expect(resolved.availability == .available)
    #expect(resolved.data.map(illustrationSHA256) == delivery.sha256)

    // The catalog resolves the same choice to the same bytes.
    let reference = IllustrationReference(selected)
    #expect(reference.edition == "1.0.0" && reference.sha256 == delivery.sha256)
    let library = try IllustrationLibrary.bundled()
    let media = IllustrationMediaSet([DirectoryMedia(BotanicalWatercolor.key, directory: folder)])
    let same = library.resolve(reference, media: media, policy: .includingCandidates)
    #expect(same.data == resolved.data && same.data != nil)
    #expect(MediaReference(reference).sha256 == selected.sha256)
}

@Test func missesAreDistinctAndTheReferenceIsKept() throws {
    let (registry, folder, edition) = try installed(admitting: [.admitted, .candidate])
    let selected = try #require(registry.select(provider: edition.series.id, item: edition.motifs[2].id))

    let empty = MediaRegistry.illustrations(admitting: [.admitted, .candidate]).resolve(selected)
    #expect(empty.availability == .providerMissing && empty.reference == selected)

    var older = selected
    older.resourceRevision = "0.9.0"
    #expect(registry.resolve(older).availability == .revisionUnavailable(stored: "0.9.0", installed: "1.0.0"))
    let library = try IllustrationLibrary.bundled()
    #expect(library.resolve(IllustrationReference(older), policy: .includingCandidates).availability == .editionMissing)

    var gone = selected
    gone.id = "art.seasonal-header.botanical-watercolor.13"
    #expect(registry.resolve(gone).availability == .itemMissing)

    var other = selected
    other.variant = "square"
    #expect(registry.resolve(other).availability == .variantMissing("square"))

    var pinned = selected
    pinned.sha256 = String(repeating: "0", count: 64)
    let changed = registry.resolve(pinned).availability
    #expect(changed == .selectionChanged(expected: pinned.sha256 ?? "", found: selected.sha256 ?? ""))

    let url = folder.appendingPathComponent("images/03-march.jpg")
    var bytes = try Data(contentsOf: url)
    bytes[bytes.count / 2] ^= 0x01
    try bytes.write(to: url)
    #expect(registry.resolve(selected).availability == .digestMismatch("images/03-march.jpg"))
    try FileManager.default.removeItem(at: url)
    #expect(registry.resolve(selected).availability == .fileMissing("images/03-march.jpg"))

    // Reinstalling the matching file restores the same selection.
    try FileManager.default.copyItem(
        at: BotanicalWatercolor.directory.appendingPathComponent("images/03-march.jpg"), to: url)
    #expect(registry.resolve(selected).availability == .available)

    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode([selected, older, gone])
    let reopened = try JSONDecoder().decode([MediaReference].self, from: saved)
    let savedAgain = try encoder.encode(reopened)
    #expect(reopened == [selected, older, gone] && savedAgain == saved)
}

@Test func theContentCheckReadsTheImageHeader() throws {
    let (_, folder, edition) = try installed(admitting: [.admitted, .candidate])
    let manifestURL = folder.appendingPathComponent(OfflineMediaProvider.manifestName)
    var json = try String(contentsOf: manifestURL, encoding: .utf8)
    json = json.replacingOccurrences(of: "\"width\" : 2172", with: "\"width\" : 2000")
    try json.write(to: manifestURL, atomically: true, encoding: .utf8)
    var registry = MediaRegistry.illustrations(admitting: [.admitted, .candidate])
    registry.register(try OfflineMediaProvider(directory: folder))
    let selected = try #require(registry.select(provider: edition.series.id, item: edition.motifs[0].id))
    #expect(registry.resolve(selected).availability == .invalidContent("size 2172×724"))
}

@Test func withoutCandidatesTheManifestListsNothing() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("provider-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let edition = try #require(try IllustrationLibrary.bundled().edition(BotanicalWatercolor.key))
    try DocumentMediaManifest.data(for: edition).write(
        to: folder.appendingPathComponent(OfflineMediaProvider.manifestName))
    let provider = try OfflineMediaProvider(directory: folder)
    #expect(provider.items.isEmpty)
}
