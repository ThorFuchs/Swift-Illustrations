// SPDX-License-Identifier: Apache-2.0
import Foundation
import ModelOnly
import Testing

let key = EditionKey(series: "art.seasonal-header.botanical-watercolor", edition: "1.0.0")

@Test func theCatalogIsBrowsableWithoutMedia() throws {
    let library = try IllustrationLibrary.bundled()
    #expect(library.series.count == 18 && library.series.map(\.id).contains(key.series))
    #expect(ModelOnly.rows(library, key, policy: .admittedOnly).isEmpty, "a candidate is not offered by default")
    let rows = ModelOnly.rows(library, key, policy: .includingCandidates)
    #expect(rows.count == 12)
    #expect(
        rows.first == "art.seasonal-header.botanical-watercolor.01 — Snowdrops, frosted evergreens, bare birch twigs.")
}

@Test func aChosenMotifResolvesToMetadataButNoBytes() throws {
    let library = try IllustrationLibrary.bundled()
    let reference = try library.reference(
        key, motif: "art.seasonal-header.botanical-watercolor.07", policy: .includingCandidates)
    let resolved = library.resolve(reference, policy: .includingCandidates)
    #expect(resolved.availability == .mediaNotInstalled)
    #expect(resolved.data == nil && resolved.file?.byteCount == 446444)
    let missing = IllustrationReference(
        series: key.series, edition: key.edition, motif: reference.motif, variant: "square")
    #expect(library.resolve(missing, policy: .includingCandidates).availability == .variantMissing("square"))
}

@Test func storedReferencesSurviveReopening() throws {
    let library = try IllustrationLibrary.bundled()
    let stored = [
        try library.reference(key, motif: "art.seasonal-header.botanical-watercolor.12", policy: .includingCandidates),
        IllustrationReference(
            series: key.series, edition: "2.0.0", motif: "art.seasonal-header.botanical-watercolor.12"),
        IllustrationReference(
            series: "art.seasonal-header.nordic-light", edition: "1.0.0", motif: "art.seasonal-header.nordic-light.01"),
        IllustrationReference(
            series: "art.seasonal-header.retired", edition: "1.0.0", motif: "art.seasonal-header.retired.01"),
    ]
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let saved = try encoder.encode(stored)
    let reopened = try JSONDecoder().decode([IllustrationReference].self, from: saved)
    #expect(reopened == stored)
    let savedAgain = try encoder.encode(reopened)
    #expect(savedAgain == saved)
    let states = reopened.map { library.resolve($0, policy: .includingCandidates).availability }
    #expect(states == [.mediaNotInstalled, .editionMissing, .mediaNotInstalled, .seriesMissing])
}
