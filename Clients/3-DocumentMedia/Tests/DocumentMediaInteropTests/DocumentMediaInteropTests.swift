// SPDX-License-Identifier: Apache-2.0
import BotanicalWatercolor
import DocumentMedia
import Foundation
import IllustrationCatalog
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
