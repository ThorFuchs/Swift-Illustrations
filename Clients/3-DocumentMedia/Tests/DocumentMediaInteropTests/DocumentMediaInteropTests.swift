// SPDX-License-Identifier: Apache-2.0
import BotanicalWatercolor
import DocumentMedia
import Foundation
import IllustrationCatalog
import IllustrationDocumentMedia
import Testing

@Test func aSwiftStylesDocumentResolvesTheEditionThroughItsOfflineProvider() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("provider-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: BotanicalWatercolor.directory, to: folder)
    let library = try IllustrationLibrary.bundled()
    let edition = try #require(library.edition(BotanicalWatercolor.key))
    try DocumentMediaManifest.data(for: edition, policy: .includingCandidates)
        .write(to: folder.appendingPathComponent(OfflineMediaProvider.manifestName))

    let registry = MediaRegistry([try OfflineMediaProvider(directory: folder)])
    let chosen = try #require(registry.reference(provider: edition.series.id, item: edition.motifs[0].id))
    #expect(chosen == MediaReference(provider: edition.series.id, id: edition.motifs[0].id, revision: "1.0.0"))
    let resolved = registry.resolve(chosen)
    #expect(resolved.availability == .available)

    let same = library.resolve(
        IllustrationReference(series: chosen.provider, edition: chosen.revision, motif: chosen.id),
        media: IllustrationMediaSet([DirectoryMedia(BotanicalWatercolor.key, directory: folder)]),
        policy: .includingCandidates)
    #expect(same.data == resolved.data && same.data != nil)

    let gone = MediaReference(
        provider: edition.series.id, id: "art.seasonal-header.botanical-watercolor.13", revision: "1.0.0")
    #expect(registry.resolve(gone).availability == .itemMissing && registry.resolve(gone).reference == gone)
}

@Test func withoutCandidatesTheProviderListsNothing() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("provider-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let edition = try #require(IllustrationLibrary.bundled().edition(BotanicalWatercolor.key))
    try DocumentMediaManifest.data(for: edition).write(
        to: folder.appendingPathComponent(OfflineMediaProvider.manifestName))
    let provider = try OfflineMediaProvider(directory: folder)
    #expect(provider.items.isEmpty)
}

@Test func aMissingProviderOrAnotherRevisionKeepsTheStoredChoice() throws {
    let library = try IllustrationLibrary.bundled()
    let edition = try #require(library.edition(BotanicalWatercolor.key))
    let chosen = try library.reference(
        BotanicalWatercolor.key, motif: edition.motifs[4].id, policy: .includingCandidates)
    let stored = StoredIllustration(chosen)
    #expect(stored.illustration == chosen)
    #expect(stored.media.revision == "1.0.0" && stored.media.variant == "banner-3x1")

    // Without the provider: kept exactly, reported as missing.
    let empty = MediaRegistry().resolve(stored)
    #expect(empty.resolution.availability == .providerMissing && empty.resolution.reference == stored.media)

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("provider-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: BotanicalWatercolor.directory, to: folder)
    var registry = MediaRegistry()
    try registry.register(edition, media: folder, policy: .includingCandidates)
    let shown = registry.resolve(stored)
    #expect(shown.resolution.availability == .available && shown.sameFile)

    // A document chosen at an older revision: DocumentMedia names the installed one and keeps
    // the stored revision; the catalog reports the edition as missing instead of substituting.
    var older = stored
    older.media.revision = "0.9.0"
    let other = registry.resolve(older)
    #expect(other.resolution.installedRevision == "1.0.0" && other.resolution.reference.revision == "0.9.0")
    let catalog = library.resolve(older.illustration, policy: .includingCandidates)
    #expect(catalog.availability == .editionMissing && catalog.otherEditions == ["1.0.0"])

    // A recorded digest that differs from the shown bytes is detected.
    var changed = stored
    changed.sha256 = String(repeating: "0", count: 64)
    #expect(!registry.resolve(changed).sameFile)

    // Saving and reopening writes the same bytes.
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode([stored, older])
    let reopened = try JSONDecoder().decode([StoredIllustration].self, from: saved)
    let savedAgain = try encoder.encode(reopened)
    #expect(reopened == [stored, older] && savedAgain == saved)
}
