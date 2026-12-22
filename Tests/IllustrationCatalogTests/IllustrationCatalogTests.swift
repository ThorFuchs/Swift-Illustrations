// SPDX-License-Identifier: Apache-2.0
import Foundation
import IllustrationCatalog
import Testing

@Test func digestAndHeadersAreRead() throws {
    #expect(illustrationSHA256(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    let jpeg = try #require(ImageHeader.read(syntheticJPEG(width: 2172, height: 724)))
    #expect(jpeg == ImageHeader(mediaType: "image/jpeg", widthPx: 2172, heightPx: 724, hasICCProfile: true))
    #expect(ImageHeader.read(syntheticJPEG(width: 4, height: 2, icc: false))?.hasICCProfile == false)
    var png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13]
    png += Array("IHDR".utf8) + [0, 0, 0, 7, 0, 0, 0, 3, 8, 2, 0, 0, 0] + [0, 0, 0, 0]
    let header = try #require(ImageHeader.read(Data(png)))
    #expect(header.mediaType == "image/png" && header.widthPx == 7 && header.heightPx == 3)
    #expect(ImageHeader.read(Data("not an image".utf8)) == nil)
}

// MARK: The bundled catalog, without media

@Test func theBundledCatalogKeepsTheSourceIDsWithoutImageData() throws {
    let library = try IllustrationLibrary.bundled()
    let key = EditionKey(series: "art.seasonal-header.botanical-watercolor", edition: "1.0.0")
    let edition = try #require(library.edition(key))
    let expected = (1...12).map { String(format: "art.seasonal-header.botanical-watercolor.%02d", $0) }
    #expect(edition.motifs.map(\.id) == expected)
    #expect(edition.status == .candidate && edition.rights.review == "pending")
    #expect(edition.previews.count == 1)
    #expect(edition.previews[0].covers == expected && !edition.previews[0].selectable)
    for motif in edition.motifs {
        let variant = try #require(motif.variant(nil))
        let delivery = try #require(variant.delivery)
        let original = try #require(variant.original)
        #expect(delivery.widthPx == 2172 && delivery.heightPx == 724 && delivery.evidence == .bytes)
        #expect(delivery.derivedFrom == original.sha256 && !original.isDistributed && original.evidence == .recorded)
    }
    #expect(edition.provenance.hostOwned == ["calendarMapping", "presentationDefaults"])
    let first = edition.motifs[0]
    #expect(first.titles == ["en": "Snowdrops and frost", "de": "Schneeglöckchen und Frost"])
    let title = try #require(first.variant(nil)?.placement?.safeArea("title"))
    #expect(title.rect == NormalizedRect(x: 0.34, y: 0.2, width: 0.32, height: 0.6))
    #expect(title.tone == "light" && title.proofInk == "#282D25" && title.minContrast == 9.456)
    #expect(first.variant(nil)?.placement?.aspectRatio == [3, 1])
    #expect(edition.rights.attribution?.contains("ImageGen") == true)
}

@Test func candidatesAreOfferedOnlyWhenTheHostOptsIn() throws {
    let library = try IllustrationLibrary.bundled()
    let key = EditionKey(series: "art.seasonal-header.botanical-watercolor", edition: "1.0.0")
    #expect(library.motifs(in: key).isEmpty)
    #expect(throws: SelectionError.candidate("\(key)/art.seasonal-header.botanical-watercolor.01")) {
        try library.reference(key, motif: "art.seasonal-header.botanical-watercolor.01")
    }
    #expect(library.motifs(in: key, policy: .includingCandidates).count == 12)
    let reference = try library.reference(
        key, motif: "art.seasonal-header.botanical-watercolor.01", policy: .includingCandidates)
    #expect(reference.variant == "banner-3x1")
    #expect(reference.sha256 == "0a0ca977ec9e65fdbe442cd6524b45f6c0ac30864f71d3b3ab22875211fa075b")
    #expect(library.resolve(reference).availability == .candidate)
    let resolved = library.resolve(reference, policy: .includingCandidates)
    #expect(resolved.availability == .mediaNotInstalled && resolved.data == nil)
    #expect(resolved.file?.path == "images/01-january.jpg")
}

/// The catalog lists 20 editions; that is not 20 releases. Admitting one is a rights decision and
/// changes this list on purpose.
@Test func noBundledEditionIsAdmittedAndTheDefaultOfferIsEmpty() throws {
    let library = try IllustrationLibrary.bundled()
    #expect(library.editions.count == 20)
    #expect(library.editions.filter { $0.status == .admitted || $0.rights.isApproved }.map(\.key.description) == [])
    #expect(library.editions.allSatisfy { library.motifs(in: $0.key).isEmpty })
    // Every edition names its license and origin while it waits for review.
    #expect(library.editions.allSatisfy { !$0.rights.license.isEmpty && $0.rights.attribution?.isEmpty == false })
    #expect(library.editions.allSatisfy { $0.provenance.source?.commit.count == 40 })
}

@Test func theDocumentMediaProjectionHidesCandidatesByDefault() throws {
    let key = EditionKey(series: "art.seasonal-header.botanical-watercolor", edition: "1.0.0")
    let edition = try #require(try IllustrationLibrary.bundled().edition(key))
    struct Probe: Decodable {
        struct Item: Decodable { var id: String }
        var format: String
        var provider: String
        var revision: String
        var items: [Item]
    }
    let hidden = try JSONDecoder().decode(Probe.self, from: try DocumentMediaManifest.data(for: edition))
    #expect(hidden.items.isEmpty)
    let shown = try JSONDecoder().decode(
        Probe.self, from: try DocumentMediaManifest.data(for: edition, policy: .includingCandidates))
    #expect(shown.format == "swift-styles.media-provider/1")
    #expect(shown.provider == edition.series.id && shown.revision == "1.0.0")
    #expect(shown.items.map(\.id) == edition.motifs.map(\.id))
}

// MARK: Offline selection with media

@Test func anOfflineSelectionResolvesToVerifiedBytes() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    let media = IllustrationMediaSet([fixture.media])
    let reference = try library.reference(fixture.edition.key, motif: "test.series.b", variant: "square")
    let resolved = library.resolve(reference, media: media)
    #expect(resolved.availability == .available)
    #expect(resolved.data.map(illustrationSHA256) == reference.sha256)
    #expect(fixture.edition.check(fixture.media).isComplete)
    #expect(library.motifs(in: fixture.edition.key).map(\.id) == ["test.series.a", "test.series.b"])
}

@Test func aMissingVariantIsReportedAndTheReferenceKept() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    let stored = IllustrationReference(
        series: "test.series", edition: "1.0.0", motif: "test.series.a", variant: "square")
    let resolved = library.resolve(stored, media: IllustrationMediaSet([fixture.media]))
    #expect(resolved.availability == .variantMissing("square"))
    #expect(resolved.reference == stored && resolved.data == nil && resolved.motif?.id == "test.series.a")
    #expect(throws: SelectionError.notFound("test.series@1.0.0/test.series.a/square")) {
        try library.reference(fixture.edition.key, motif: "test.series.a", variant: "square")
    }
}

@Test func aChangedOrInvalidFileIsNeverShown() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    let media = IllustrationMediaSet([fixture.media])
    let reference = try library.reference(fixture.edition.key, motif: "test.series.a")
    let url = fixture.directory.appendingPathComponent("images/0-banner.jpg")
    let original = try Data(contentsOf: url)

    var changed = original
    changed[changed.count - 3] ^= 0xFF
    try changed.write(to: url)
    #expect(library.resolve(reference, media: media).availability == .fileChanged("images/0-banner.jpg"))
    #expect(library.resolve(reference, media: media).data == nil)

    try FileManager.default.removeItem(at: url)
    #expect(library.resolve(reference, media: media).availability == .fileMissing("images/0-banner.jpg"))
    #expect(fixture.edition.check(fixture.media).problems["images/0-banner.jpg"] == .missing)

    // Same digest recorded for wrong dimensions: the header check refuses it.
    try original.write(to: url)
    var edition = fixture.edition
    edition.motifs[0].variants[0].files[0].widthPx = 301
    let wrong = try IllustrationLibrary([edition])
    #expect(wrong.resolve(reference, media: media).availability == .fileInvalid("images/0-banner.jpg", "size 300×100"))
}

@Test func aDocumentPinsTheDigestItChose() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    var reference = try library.reference(fixture.edition.key, motif: "test.series.a")
    let catalogDigest = try #require(reference.sha256)
    reference.sha256 = String(repeating: "a", count: 64)
    #expect(library.resolve(reference).availability == .digestMismatch(catalog: catalogDigest))
}

@Test func duplicateIDsAreRejected() throws {
    let fixture = try makeFixture()
    var twice = fixture.edition
    twice.motifs[1].id = twice.motifs[0].id
    #expect(throws: CatalogError.duplicateID("test.series.a")) { try twice.validate() }
    #expect(throws: CatalogError.duplicateID("test.series@1.0.0")) {
        try IllustrationLibrary([fixture.edition, fixture.edition])
    }
    let other = try makeFixture(series: "other.series", motifIDs: ["test.series.a"])
    #expect(throws: CatalogError.duplicateID("test.series.a")) {
        try IllustrationLibrary([fixture.edition, other.edition])
    }
    let next = try makeFixture(version: "1.1.0")
    let both = try IllustrationLibrary([next.edition, fixture.edition])
    #expect(both.editions.map(\.edition) == ["1.0.0", "1.1.0"], "a motif keeps its ID across editions")

    var json = try JSONEncoder().encode(twice)
    #expect(throws: CatalogError.duplicateID("test.series.a")) { try Edition.decode(json) }
    var escaping = fixture.edition
    escaping.motifs[0].variants[0].files[0].path = "../outside.jpg"
    json = try JSONEncoder().encode(escaping)
    #expect(throws: CatalogError.invalid("test.series.a/banner-3x1: unsafe path ../outside.jpg")) {
        try Edition.decode(json)
    }
}

@Test func admittedContentNeedsApprovedRights() throws {
    var edition = try makeFixture().edition
    edition.rights.review = "pending"
    #expect(throws: CatalogError.invalid("test.series@1.0.0: admitted without approved rights review")) {
        try edition.validate()
    }
    let candidate = try makeFixture(status: .candidate)
    let library = try IllustrationLibrary([candidate.edition])
    #expect(library.motifs(in: candidate.edition.key).isEmpty)
}

// MARK: Missing IDs and reopening

/// A document as a host might store it: references only, no image data.
struct Document: Codable, Equatable {
    var title: String
    var illustrations: [IllustrationReference]
}

@Test func missingIDsSurviveAndReopeningWithTheSameRevisionIsStable() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    let media = IllustrationMediaSet([fixture.media])
    let chosen = try library.reference(fixture.edition.key, motif: "test.series.b")
    let document = Document(
        title: "Reopen",
        illustrations: [
            chosen,
            IllustrationReference(series: "test.series", edition: "1.0.0", motif: "test.series.gone"),
            IllustrationReference(series: "test.series", edition: "0.9.0", motif: "test.series.a"),
            IllustrationReference(series: "unknown.series", edition: "3", motif: "x", variant: "wide", sha256: nil),
        ])
    let first = document.illustrations.map { library.resolve($0, media: media) }
    #expect(first.map(\.availability) == [.available, .motifMissing, .editionMissing, .seriesMissing])
    #expect(first[2].otherEditions == ["1.0.0"])

    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode(document)
    let reopened = try JSONDecoder().decode(Document.self, from: saved)
    #expect(reopened == document)
    let second = reopened.illustrations.map { library.resolve($0, media: media) }
    #expect(second == first)
    let savedAgain = try encoder.encode(reopened)
    #expect(savedAgain == saved, "saving again writes the same bytes")

    // Without media the same document still opens and keeps every reference.
    let modelOnly = reopened.illustrations.map { library.resolve($0) }
    #expect(modelOnly.map(\.reference) == document.illustrations)
    #expect(modelOnly[0].availability == .mediaNotInstalled)
}

@Test func inconsistentPreviewAndPlacementFailExplicitly() throws {
    var edition = try makeFixture().edition
    let file = edition.motifs[0].variants[0].files[0]
    var sheet = file
    sheet.role = .preview
    sheet.path = "preview.jpg"
    edition.previews = [
        EditionPreview(
            role: "contact-sheet", selectable: false, covers: ["test.series.a", "test.series.zzz"],
            coversEvidence: "recorded", embeddedText: true, file: sheet)
    ]
    #expect(throws: CatalogError.invalid("test.series@1.0.0 preview covers unknown motif test.series.zzz")) {
        try edition.validate()
    }
    edition.previews[0].covers = ["test.series.a", "test.series.a"]
    #expect(throws: CatalogError.invalid("test.series@1.0.0 preview covers a motif twice")) { try edition.validate() }
    edition.previews[0].covers = ["test.series.a", "test.series.b"]
    edition.previews[0].selectable = true
    #expect(throws: CatalogError.invalid("test.series@1.0.0: a preview is never selectable")) {
        try edition.validate()
    }
    edition.previews[0].selectable = false
    edition.previews[0].file.path = file.path
    #expect(throws: CatalogError.duplicateID(file.path ?? "")) { try edition.validate() }
    edition.previews = []

    edition.motifs[0].variants[0].placement = Placement(
        aspectRatio: [2, 1], focalPoint: NormalizedPoint(x: 0.5, y: 0.5))
    #expect(throws: CatalogError.invalid("test.series.a/banner-3x1: aspect ratio [2, 1] does not match 300×100")) {
        try edition.validate()
    }
    let outside = SafeArea(role: "title", rect: NormalizedRect(x: 0.8, y: 0.2, width: 0.3, height: 0.5))
    edition.motifs[0].variants[0].placement = Placement(
        aspectRatio: [3, 1], focalPoint: NormalizedPoint(x: 0.5, y: 0.5), safeAreas: [outside])
    #expect(throws: CatalogError.invalid("test.series.a/banner-3x1: title area outside the image")) {
        try edition.validate()
    }
}

@Test func reinstallingTheMatchingMediaRestoresAvailability() throws {
    let fixture = try makeFixture()
    let library = try IllustrationLibrary([fixture.edition])
    let reference = try library.reference(fixture.edition.key, motif: "test.series.a")
    let saved = fixture.directory.deletingLastPathComponent().appendingPathComponent("saved-\(UUID().uuidString)")
    try FileManager.default.moveItem(at: fixture.directory, to: saved)
    var media = IllustrationMediaSet([fixture.media])
    #expect(library.resolve(reference, media: media).availability == .fileMissing("images/0-banner.jpg"))
    #expect(library.resolve(reference).availability == .mediaNotInstalled)
    try FileManager.default.moveItem(at: saved, to: fixture.directory)
    media.register(DirectoryMedia(fixture.edition.key, directory: fixture.directory))
    let restored = library.resolve(reference, media: media)
    #expect(restored.availability == .available && restored.reference == reference)
}

@Test func aThirdPartyNoticeMustBeInstalledWithTheFiles() throws {
    let fixture = try makeFixture()
    var edition = fixture.edition
    edition.rights.notices = ["LICENSE-fixture.txt"]
    let media = DirectoryMedia(edition.key, directory: fixture.directory)
    #expect(edition.check(media).problems == ["LICENSE-fixture.txt": .missing])
    try Data("fixture notice\n".utf8).write(to: fixture.directory.appendingPathComponent("LICENSE-fixture.txt"))
    #expect(edition.check(media).isComplete)
}

@Test func theBundledCatalogHoldsAllSixteenSeasonalHeaderEditions() throws {
    let library = try IllustrationLibrary.bundled()
    let headers = library.editions.filter { $0.series.role == "seasonal.header" }
    #expect(headers.count == 16)
    let motifs = headers.flatMap(\.motifs)
    #expect(motifs.count == 192 && Set(motifs.map(\.id)).count == 192)
    #expect(library.editions.allSatisfy { $0.status == .candidate && $0.rights.review == "pending" })
    #expect(library.editions.allSatisfy { library.motifs(in: $0.key).isEmpty })
    let withNotices = headers.filter { $0.rights.notices != nil }.map(\.series.id)
    #expect(withNotices == ["art.seasonal-header.zodiac-celestial-figures", "art.seasonal-header.zodiac-starlight"])
    let fuji = try #require(library.editions.first { $0.series.id == "art.seasonal-header.twelve-faces-of-fuji" })
    #expect(fuji.previews.map(\.role) == ["contact-sheet", "title-specimen", "title-specimen-ja"])
    #expect(headers.allSatisfy { $0.previews.allSatisfy { $0.coversEvidence == "pixel-compare" } })
}

// MARK: Solar terms: layers and composites

@Test func solarTermsKeepSourceIDsNamesAndOptionalInscriptions() throws {
    let library = try IllustrationLibrary.bundled()
    let terms = try #require(library.edition(EditionKey(series: "solar-terms.yellow-river", edition: "1.0.0")))
    #expect(terms.series.role == "solar-term.artwork" && terms.motifs.count == 24)
    let jingzhe = try #require(terms.motif("solar-terms.yellow-river.03-jingzhe"))
    #expect(jingzhe.sourceID == "03-jingzhe" && jingzhe.ordinal == 3)
    #expect(jingzhe.titles?["zh-Hant"] == "驚蟄" && jingzhe.titles?["zh-Hans"] == "惊蛰")
    #expect(jingzhe.titles?["zh-Latn-pinyin"] == "Jīngzhé" && jingzhe.titles?["de"] == "Erwachen der Insekten")
    let inscriptions = try #require(jingzhe.variant(nil)).layers("inscription")
    #expect(inscriptions.map(\.language) == ["zh-Hans", "zh-Hant"])
    #expect(inscriptions.allSatisfy { !$0.defaultVisible && $0.file.mediaType == "image/png" })
    // Where Simplified and Traditional agree, both layers share one plate.
    let lichun = try #require(terms.motif("solar-terms.yellow-river.01-lichun")?.variant(nil)).layers("inscription")
    #expect(Set(lichun.map(\.file.path)) == ["inscriptions/01-lichun-zh-Hant.png"])
    #expect(terms.distributedFiles.filter { $0.role == .layer }.count == 29)
    #expect(terms.provenance.hostOwned?.contains("calendarSelection") == true)
    let specimen = try #require(terms.previews.first { $0.role == "inscription-specimen" })
    #expect(specimen.covers.isEmpty && !specimen.selectable)
}

@Test func monthCompositesNameTheTermsTheyWereBuiltFrom() throws {
    let library = try IllustrationLibrary.bundled()
    let months = try #require(
        library.edition(EditionKey(series: "solar-terms.yellow-river.months", edition: "1.0.0")))
    #expect(months.series.role == "solar-term.gregorian-month" && months.motifs.count == 12)
    let january = try #require(months.motif("solar-terms.yellow-river.months.01"))
    #expect(
        january.composedOf?.map(\.motif) == [
            "solar-terms.yellow-river.23-xiaohan", "solar-terms.yellow-river.24-dahan",
        ])
    #expect(january.composedOf?.map(\.region) == ["left", "right"])
}

@Test func aCompositeWhoseSourceChangedIsRejected() throws {
    let fixture = try makeFixture()
    let source = fixture.edition.motifs[0]
    let digest = try #require(source.variant(nil)?.delivery?.sha256)
    var composite = try makeFixture(series: "test.composite", motifIDs: ["test.composite.a", "test.composite.b"])
        .edition
    composite.motifs[0].composedOf = [Component(motif: source.id, sha256: digest, region: "left")]
    #expect(try IllustrationLibrary([fixture.edition, composite]).editions.count == 2)
    #expect(
        throws: CatalogError.invalid(
            "test.composite.a: composed of test.series.a \(digest.prefix(12)), not in the library")
    ) {
        try IllustrationLibrary([composite])
    }
    let changed = String(repeating: "0", count: 64)
    composite.motifs[0].composedOf = [Component(motif: source.id, sha256: changed, region: "left")]
    #expect(
        throws: CatalogError.invalid("test.composite.a: composed of test.series.a 000000000000, not in the library")
    ) {
        try IllustrationLibrary([fixture.edition, composite])
    }
}

@Test func onlyIdenticalLayersMayShareAFile() throws {
    var edition = try makeFixture().edition
    let plate = IllustrationFile(
        role: .layer, path: "images/plate.png", mediaType: "image/png", widthPx: 10, heightPx: 20, byteCount: 5,
        sha256: String(repeating: "a", count: 64), evidence: .bytes, status: .admitted)
    let layers = ["zh-Hans", "zh-Hant"].map {
        Layer(role: "inscription", language: $0, text: "立春", defaultVisible: false, file: plate)
    }
    edition.motifs[0].variants[0].layers = layers
    try edition.validate()
    #expect(edition.distributedFiles.filter { $0.role == .layer }.count == 1)
    var other = plate
    other.sha256 = String(repeating: "b", count: 64)
    edition.motifs[0].variants[0].layers?[1].file = other
    #expect(throws: CatalogError.duplicateID("images/plate.png")) { try edition.validate() }
    // A delivery path may never be reused, not even by a layer.
    var reused = plate
    reused.path = "images/0-banner.jpg"
    edition.motifs[0].variants[0].layers = [layers[0]]
    edition.motifs[0].variants[0].layers?[0].file = reused
    #expect(throws: CatalogError.duplicateID("images/0-banner.jpg")) { try edition.validate() }
}

// MARK: Vector catalogs

@Test func svgHeadersReportTheRootViewBox() throws {
    let icon = Data(
        """
        <!--
        category: Health
        -->
        <svg
          xmlns="http://www.w3.org/2000/svg" width="24" height="24"
          viewBox="0 0 24 24" fill="none" stroke="currentColor"
        ><path d="M8 12h.01" /></svg>
        """.utf8)
    #expect(
        ImageHeader.read(icon)
            == ImageHeader(mediaType: "image/svg+xml", widthPx: 24, heightPx: 24, hasICCProfile: false))
    let ornament = Data(
        """
        <?xml version='1.0' encoding='utf-8'?>
        <!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 772.3031722165755 1000.0"><g/></svg>
        """.utf8)
    #expect(ImageHeader.svgViewBox(ornament) == [0, 0, 772.3031722165755, 1000])
    #expect(ImageHeader.read(ornament)?.widthPx == 772 && ImageHeader.read(ornament)?.heightPx == 1000)
    #expect(ImageHeader.read(Data("<html><svg viewBox='0 0 1 1'/></html>".utf8)) == nil)
}

@Test func iconsKeepSemanticNamesAndNeverInventAVariant() throws {
    let library = try IllustrationLibrary.bundled()
    let icons = try #require(library.edition(EditionKey(series: "icon.tabler", edition: "1.0.0")))
    #expect(icons.series.role == "icon" && icons.motifs.count == 611)
    #expect(icons.motifs.flatMap(\.variants).count == 879)
    #expect(Set(icons.distributedFiles.map(\.path)).count == 869)
    #expect(icons.motifs.filter { $0.tier == "core" }.count == 157)
    #expect(icons.rights.license == "MIT" && icons.rights.notices == ["LICENSE-tabler.txt"])
    let braille = try #require(icons.motif("accessibility.braille"))
    #expect(braille.sourceID == "braille" && braille.variants.map(\.name) == ["outline"])
    #expect(braille.keywords?.contains("tactile") == true)
    let reference = try library.reference(icons.key, motif: braille.id, policy: .includingCandidates)
    let filled = IllustrationReference(
        series: reference.series, edition: reference.edition, motif: reference.motif, variant: "filled")
    #expect(library.resolve(filled, policy: .includingCandidates).availability == .variantMissing("filled"))
    let outline = try #require(braille.variant(nil)?.delivery)
    #expect(
        outline.mediaType == "image/svg+xml" && outline.viewBox == [0, 0, 24, 24] && outline.sourceID == "TBL-01685")
    #expect(braille.variant(nil)?.tint == "currentColor")
    // One drawing under two names, as the curation records it.
    let save = try #require(icons.motif("actions.save")?.variant(nil)?.delivery)
    let floppy = try #require(icons.motif("devices.floppyDisk")?.variant(nil)?.delivery)
    #expect(save == floppy && save.path == "outline/device-floppy.svg")
}

@Test func ornamentsChainTheirDeliveryToTheRawPublication() throws {
    let library = try IllustrationLibrary.bundled()
    let ornaments = try #require(library.edition(EditionKey(series: "ornament.vector", edition: "1.0.0")))
    #expect(ornaments.motifs.map(\.sourceID) == ["fs-132353", "fs-45708", "fs-60061"])
    for motif in ornaments.motifs {
        let variant = try #require(motif.variant(nil))
        let delivery = try #require(variant.delivery)
        let staticCopy = try #require(variant.original)
        let raw = try #require(variant.files.first { $0.sha256 == staticCopy.derivedFrom })
        #expect(delivery.path?.hasSuffix("normalized.svg") == true && raw.path?.hasSuffix("source.svg") == true)
        #expect(variant.tint == nil, "ornaments keep their own paint")
    }
    #expect(ornaments.rights.notices == ["NOTICE-ornaments.md"])
}

@Test func onlyRecordsOfOneUpstreamAssetMayShareAFile() throws {
    var edition = try makeFixture().edition
    var shared = try #require(edition.motifs[0].variants[0].delivery)
    shared.sourceID = "UP-1"
    edition.motifs[0].variants[0].files = [shared]
    edition.motifs[1].variants[0].files = [shared]
    try edition.validate()
    shared.sourceID = nil
    edition.motifs[0].variants[0].files = [shared]
    edition.motifs[1].variants[0].files = [shared]
    #expect(throws: CatalogError.duplicateID("images/0-banner.jpg")) { try edition.validate() }
}
