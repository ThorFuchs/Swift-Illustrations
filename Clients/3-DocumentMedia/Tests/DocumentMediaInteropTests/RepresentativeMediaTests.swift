// SPDX-License-Identifier: Apache-2.0
// One seasonal header, one calendar month, one Tabler icon and one vector ornament through a whole
// document life: choose, save, change the theme, lose and reinstall the provider, reopen.
// All four are candidates, so the host opts in to them by name (review mode).
import BotanicalWatercolor
import DocumentMedia
import DocumentStyles
import Foundation
import IllustrationCatalog
import IllustrationDocumentMedia
import TablerIcons
import Testing
import VectorOrnaments
import YellowRiverMonths

struct Representative: Sendable, CustomStringConvertible {
    var key: EditionKey
    var directory: URL
    var motif: String
    var variant: String
    var mediaType: String
    var license: String
    var notice: String?

    var description: String { motif }
}

let representatives = [
    Representative(
        key: BotanicalWatercolor.key, directory: BotanicalWatercolor.directory,
        motif: "art.seasonal-header.botanical-watercolor.01", variant: "banner-3x1", mediaType: "image/jpeg",
        license: "Apache-2.0"),
    Representative(
        key: YellowRiverMonths.key, directory: YellowRiverMonths.directory,
        motif: "solar-terms.yellow-river.months.01", variant: "banner-3x1", mediaType: "image/jpeg",
        license: "Apache-2.0"),
    Representative(
        key: TablerIcons.key, directory: TablerIcons.directory, motif: "actions.save", variant: "outline",
        mediaType: "image/svg+xml", license: "MIT", notice: "LICENSE-tabler.txt"),
    Representative(
        key: VectorOrnaments.key, directory: VectorOrnaments.directory, motif: "ornament.fs-60061",
        variant: "vector", mediaType: "image/svg+xml", license: "LicenseRef-Public-Domain",
        notice: "NOTICE-ornaments.md"),
]

struct StyledDocument: Codable, Equatable {
    var themeID: UUID
    var media: MediaReference
}

/// Counts file reads, to prove that a theme change causes none.
final class CountingProvider: MediaProvider, @unchecked Sendable {
    let base: OfflineMediaProvider
    private let lock = NSLock()
    private var count = 0
    init(_ base: OfflineMediaProvider) { self.base = base }
    var reads: Int { lock.withLock { count } }
    var id: String { base.id }
    var revision: String { base.revision }
    var catalogRevision: String? { base.catalogRevision }
    var items: [MediaItem] { base.items }
    func data(_ item: MediaItem, _ variant: MediaVariant) -> Data? {
        lock.withLock { count += 1 }
        return base.data(item, variant)
    }
    func problem(_ item: MediaItem, _ variant: MediaVariant) -> MediaAvailability? { base.problem(item, variant) }
}

/// A host view: it resolves media when the reference changes, and never because the theme did.
struct HostView {
    let registry: MediaRegistry
    private(set) var shown: MediaResolution?
    private(set) var themeID: UUID?

    init(registry: MediaRegistry) { self.registry = registry }

    mutating func render(_ document: StyledDocument) {
        themeID = document.themeID
        if shown?.reference != document.media { shown = registry.resolve(document.media) }
    }
}

/// Installs a writable copy of an edition and returns its review registry.
func install(_ item: Representative, at folder: URL) throws -> MediaRegistry {
    try FileManager.default.copyItem(at: item.directory, to: folder)
    var registry = MediaRegistry.illustrations(admitting: [.admitted, .candidate])
    let edition = try #require(try IllustrationLibrary.bundled().edition(item.key))
    try registry.register(edition, media: folder, policy: .includingCandidates)
    return registry
}

@Test(arguments: representatives)
func aSelectionKeepsItsIdentityAndBytesThroughItsWholeLife(item: Representative) throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("life-\(UUID().uuidString)")
    let saved = folder.appendingPathExtension("json")
    defer {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.removeItem(at: saved)
    }
    let edition = try #require(try IllustrationLibrary.bundled().edition(item.key))
    let file = try #require(edition.motif(item.motif)?.variant(item.variant)?.delivery)
    let path = try #require(file.path)
    let registry = try install(item, at: folder)
    let reference = try #require(
        registry.select(provider: item.key.series, item: item.motif, variant: item.variant))
    let commit = try #require(edition.provenance.source?.commit)
    // Series, edition, motif, variant, catalogue revision and digest are separate fields.
    #expect(reference.provider == item.key.series && reference.resourceRevision == item.key.edition)
    #expect(reference.id == item.motif && reference.variant == item.variant && reference.sha256 == file.sha256)
    #expect(reference.catalogRevision == "\(item.key.edition)+\(commit.prefix(7))")

    let first = registry.resolve(reference)
    let bytes = try #require(first.data)
    #expect(first.availability == .available && first.variant?.mediaType == item.mediaType)
    #expect(illustrationSHA256(bytes) == file.sha256)

    // Theme changes: same reference, same bytes, no file read.
    let counting = CountingProvider(try OfflineMediaProvider(directory: folder))
    var view = HostView(registry: MediaRegistry([counting], admitting: [.admitted, .candidate]))
    var document = StyledDocument(themeID: BuiltinThemes.all[0].id, media: reference)
    view.render(document)
    let reads = counting.reads
    #expect(reads == 1 && BuiltinThemes.all.count > 1)
    for theme in BuiltinThemes.all {
        document.themeID = theme.id
        view.render(document)
        #expect(view.themeID == theme.id && document.media == reference && view.shown?.data == bytes)
    }
    #expect(counting.reads == reads, "a theme change must not read media")

    // Saved, and reopened without the provider: the reference is kept.
    try JSONEncoder().encode(document).write(to: saved)
    try FileManager.default.removeItem(at: folder)
    let reopened = try JSONDecoder().decode(StyledDocument.self, from: Data(contentsOf: saved))
    #expect(reopened == document)
    let bare = MediaRegistry.illustrations(admitting: [.admitted, .candidate]).resolve(reopened.media)
    #expect(bare.availability == .providerMissing && bare.reference == reference && bare.data == nil)

    // Reinstalled, then without its file, then with another byte.
    let again = try install(item, at: folder)
    let restored = again.resolve(reopened.media)
    #expect(restored.availability == .available && restored.data == bytes)
    let url = folder.appendingPathComponent(path)
    try FileManager.default.removeItem(at: url)
    #expect(again.resolve(reopened.media).availability == .fileMissing(path))
    var changed = bytes
    changed[changed.count / 2] ^= 0x01
    try changed.write(to: url)
    let refused = again.resolve(reopened.media)
    #expect(refused.availability == .digestMismatch(path) && refused.data == nil)
    #expect(refused.reference == reference)
}

@Test(arguments: representatives)
func aProductionHostHasAValidEmptyOffer(item: Representative) throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("prod-\(UUID().uuidString)")
    try FileManager.default.copyItem(at: item.directory, to: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    let edition = try #require(try IllustrationLibrary.bundled().edition(item.key))
    var registry = MediaRegistry.illustrations()
    try registry.register(edition, media: folder)
    // `catalog` ignores the admission status, so the candidates must not even be listed.
    #expect(registry.catalog.isEmpty && registry.search().isEmpty)
    let stored = MediaReference(provider: item.key.series, id: item.motif, revision: item.key.edition)
    let resolved = registry.resolve(stored)
    #expect(resolved.availability == .itemMissing && resolved.data == nil && resolved.reference == stored)
    // Admitting candidates in the registry alone does not bring them back either.
    var half = MediaRegistry.illustrations(admitting: [.admitted, .candidate])
    try half.register(edition, media: folder)
    #expect(half.search().isEmpty)
}

@Test(arguments: representatives)
func licenseOriginAndNoticeTravelWithTheMedia(item: Representative) throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rights-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let registry = try install(item, at: folder)
    let edition = try #require(try IllustrationLibrary.bundled().edition(item.key))
    let listed = try #require(registry.catalog.first { $0.item.id == item.motif }?.item)
    let commit = try #require(edition.provenance.source?.commit)
    #expect(listed.license == item.license && edition.rights.license == item.license)
    #expect(listed.provenance.contains(commit.prefix(7)) && listed.provenance.contains("rights review pending"))
    #expect(edition.rights.attribution?.isEmpty == false)
    #expect(edition.rights.notices == item.notice.map { [$0] })
    if let notice = item.notice {
        let text = try String(contentsOf: folder.appendingPathComponent(notice), encoding: .utf8)
        #expect(text.contains(item.license == "MIT" ? "MIT License" : "FreeSVG"))
    }
}

@Test func vectorFilesKeepTheirViewBoxAndPaint() throws {
    let library = try IllustrationLibrary.bundled()
    let (registry, _, folder) = try installedVectors(admitting: [.admitted, .candidate])
    let icon = try #require(registry.select(provider: TablerIcons.key.series, item: "actions.save"))
    let iconData = try #require(registry.resolve(icon).data)
    #expect(ImageHeader.svgViewBox(iconData) == [0, 0, 24, 24])
    #expect(paint(iconData) == ["fill=\"none\"", "stroke=\"currentColor\""])

    let ornaments = try #require(library.edition(VectorOrnaments.key))
    for motif in ornaments.motifs {
        let reference = try #require(registry.select(provider: VectorOrnaments.key.series, item: motif.id))
        let data = try #require(registry.resolve(reference).data)
        let variant = try #require(motif.variant(nil))
        #expect(ImageHeader.svgViewBox(data) == variant.delivery?.viewBox, "\(motif.id)")
        // The delivered paint is that of the unchanged publication it was derived from.
        let raw = try #require(variant.files.first { $0.path?.hasSuffix("source.svg") == true })
        let source = try Data(contentsOf: folder.appendingPathComponent(try #require(raw.path)))
        #expect(illustrationSHA256(source) == raw.sha256)
        #expect(paint(data) == paint(source), "\(motif.id)")
    }
}

/// Every explicit fill, stroke and style value of an SVG, in document order.
func paint(_ svg: Data) -> [String] {
    let text = String(decoding: svg, as: UTF8.self)
    return text.matches(of: /\b(?:fill|stroke|style)="[^"]*"/).map { String($0.output) }
}
