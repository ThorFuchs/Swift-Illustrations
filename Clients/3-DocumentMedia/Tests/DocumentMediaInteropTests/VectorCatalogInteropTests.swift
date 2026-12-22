// SPDX-License-Identifier: Apache-2.0
// The optional icon and ornament catalogs through Swift-Styles DocumentMedia contract version 1.
import DocumentMedia
import Foundation
import IllustrationCatalog
import IllustrationDocumentMedia
import TablerIcons
import Testing
import VectorOrnaments

/// Writable copies of both vector catalogs, registered in one registry.
func installedVectors(admitting: Set<MediaStatus>) throws -> (registry: MediaRegistry, icons: URL, ornaments: URL) {
    let library = try IllustrationLibrary.bundled()
    var registry = MediaRegistry.illustrations(admitting: admitting)
    var folders: [URL] = []
    for (key, directory) in [
        (TablerIcons.key, TablerIcons.directory), (VectorOrnaments.key, VectorOrnaments.directory),
    ] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("vectors-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: directory, to: folder)
        try registry.register(try #require(library.edition(key)), media: folder, policy: .includingCandidates)
        folders.append(folder)
    }
    return (registry, folders[0], folders[1])
}

@Test func theDefaultSelectionOffersNoCandidates() throws {
    let production = try installedVectors(admitting: [.admitted])
    #expect(production.registry.search().isEmpty)
    #expect(production.registry.select(provider: "icon.tabler", item: "actions.save") == nil)
    let stored = MediaReference(provider: "icon.tabler", id: "actions.save", revision: "1.0.0")
    #expect(production.registry.resolve(stored).availability == .notAdmitted(.candidate))
}

@Test func theCandidateViewListsEveryIconAndOrnament() throws {
    let review = try installedVectors(admitting: [.admitted, .candidate])
    let found = review.registry.search()
    #expect(found.filter { $0.provider == "icon.tabler" }.count == 611)
    #expect(
        found.filter { $0.provider == "ornament.vector" }.map(\.item.id).sorted() == [
            "ornament.fs-132353", "ornament.fs-45708", "ornament.fs-60061",
        ])
    // Tabler tags reach the picker as keywords.
    #expect(review.registry.search("floppy").map(\.item.id).contains("actions.save"))
}

@Test func aMissingFilledIconStaysMissing() throws {
    let (registry, _, _) = try installedVectors(admitting: [.admitted, .candidate])
    #expect(registry.select(provider: "icon.tabler", item: "accessibility.braille", variant: "filled") == nil)
    var stored = try #require(registry.select(provider: "icon.tabler", item: "accessibility.braille"))
    stored.variant = "filled"
    stored.sha256 = nil
    #expect(registry.resolve(stored).availability == .variantMissing("filled"))
}

@Test func twoNamesForTheSameFileKeepTheirOwnIDs() throws {
    let (registry, _, _) = try installedVectors(admitting: [.admitted, .candidate])
    let save = try #require(registry.select(provider: "icon.tabler", item: "actions.save"))
    let floppy = try #require(registry.select(provider: "icon.tabler", item: "devices.floppyDisk"))
    #expect(save.id != floppy.id && save.sha256 == floppy.sha256)
    #expect(registry.resolve(save).availability == .available)
    #expect(registry.resolve(floppy).availability == .available)
    #expect(registry.resolve(save).item?.id == "actions.save")
    #expect(IllustrationReference(save).motif == "actions.save")
    #expect(IllustrationReference(floppy).motif == "devices.floppyDisk")
    #expect(MediaReference(IllustrationReference(floppy)).id == "devices.floppyDisk")
}

@Test func theDigestGuardsEveryVectorFile() throws {
    let (registry, icons, _) = try installedVectors(admitting: [.admitted, .candidate])
    let selected = try #require(registry.select(provider: "icon.tabler", item: "actions.save"))
    let url = icons.appendingPathComponent("outline/device-floppy.svg")
    var bytes = try Data(contentsOf: url)
    bytes[bytes.count / 2] ^= 0x01
    try bytes.write(to: url)
    #expect(registry.resolve(selected).availability == .digestMismatch("outline/device-floppy.svg"))
}

@Test func aReferenceWithoutItsProviderIsKeptUnchanged() throws {
    let (registry, _, _) = try installedVectors(admitting: [.admitted, .candidate])
    let icon = try #require(registry.select(provider: "icon.tabler", item: "devices.floppyDisk"))
    let ornament = try #require(registry.select(provider: "ornament.vector", item: "ornament.fs-60061"))
    let bare = MediaRegistry.illustrations(admitting: [.admitted, .candidate])
    for stored in [icon, ornament] {
        let resolved = bare.resolve(stored)
        #expect(resolved.availability == .providerMissing && resolved.reference == stored)
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode([icon, ornament])
    let reopened = try JSONDecoder().decode([MediaReference].self, from: saved)
    let savedAgain = try encoder.encode(reopened)
    #expect(reopened == [icon, ornament] && savedAgain == saved)
}

@Test func anOrnamentKeepsItsOwnPaint() throws {
    let library = try IllustrationLibrary.bundled()
    let (registry, _, ornaments) = try installedVectors(admitting: [.admitted, .candidate])

    // Icons take their colour from the host; ornaments carry their own.
    let icons = try #require(library.edition(TablerIcons.key))
    #expect(icons.motifs.allSatisfy { $0.variants.allSatisfy { $0.tint == "currentColor" } })
    let edition = try #require(library.edition(VectorOrnaments.key))
    #expect(edition.motifs.allSatisfy { $0.variants.allSatisfy { $0.tint == nil } })

    // The seal is delivered as the normalized file with its white ground.
    let selected = try #require(registry.select(provider: "ornament.vector", item: "ornament.fs-60061"))
    let resolved = registry.resolve(selected)
    #expect(resolved.availability == .available && resolved.variant?.file == "fs-60061/normalized.svg")
    let svg = String(decoding: try #require(resolved.data), as: UTF8.self)
    #expect(svg.contains("fill=\"#FFFFFF\"") && !svg.contains("currentColor"))

    // Only the normalized file is selectable; without it the selection reports the file missing
    // instead of falling back to the raw publication.
    let item = try #require(resolved.item)
    #expect(item.variants.map(\.file) == ["fs-60061/normalized.svg"])
    try FileManager.default.removeItem(at: ornaments.appendingPathComponent("fs-60061/normalized.svg"))
    #expect(registry.resolve(selected).availability == .fileMissing("fs-60061/normalized.svg"))
}
