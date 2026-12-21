import AlpineReverie
import ArtNouveauSeasons
import BotanicalWatercolor
import CelestialNocturne
// SPDX-License-Identifier: Apache-2.0
// One table-driven check over every media product: each installed file matches its manifest
// byte for byte, every notice is present, and every motif resolves offline.
import Foundation
import GentleWildlife
import IllustrationCatalog
import JapaneseSeasons
import MediterraneanLight
import NordicLight
import OldAppleTree
import PolarLights
import SeasonalHarvest
import TablerIcons
import Testing
import TwelveFacesOfFuji
import VectorOrnaments
import WoodlandBrook
import WoodlandWhispers
import YellowRiverMonths
import YellowRiverSolarTerms
import ZodiacCelestialFigures
import ZodiacStarlight

let installed: [(EditionKey, DirectoryMedia)] = [
    (AlpineReverie.key, AlpineReverie.media),
    (ArtNouveauSeasons.key, ArtNouveauSeasons.media),
    (BotanicalWatercolor.key, BotanicalWatercolor.media),
    (CelestialNocturne.key, CelestialNocturne.media),
    (GentleWildlife.key, GentleWildlife.media),
    (JapaneseSeasons.key, JapaneseSeasons.media),
    (MediterraneanLight.key, MediterraneanLight.media),
    (NordicLight.key, NordicLight.media),
    (OldAppleTree.key, OldAppleTree.media),
    (PolarLights.key, PolarLights.media),
    (SeasonalHarvest.key, SeasonalHarvest.media),
    (TwelveFacesOfFuji.key, TwelveFacesOfFuji.media),
    (WoodlandBrook.key, WoodlandBrook.media),
    (WoodlandWhispers.key, WoodlandWhispers.media),
    (ZodiacCelestialFigures.key, ZodiacCelestialFigures.media),
    (ZodiacStarlight.key, ZodiacStarlight.media),
    (YellowRiverSolarTerms.key, YellowRiverSolarTerms.media),
    (YellowRiverMonths.key, YellowRiverMonths.media),
    (TablerIcons.key, TablerIcons.media),
    (VectorOrnaments.key, VectorOrnaments.media),
]

@Test func everyCatalogEditionHasExactlyOneMediaProduct() throws {
    let library = try IllustrationLibrary.bundled()
    #expect(Set(installed.map(\.0)) == Set(library.editions.map(\.key)))
    #expect(installed.allSatisfy { $0.0 == $0.1.key })
}

@Test(arguments: installed.indices)
func everyInstalledFileMatchesItsManifest(index: Int) throws {
    let (key, media) = installed[index]
    let edition = try #require(try IllustrationLibrary.bundled().edition(key))
    let check = edition.check(media)
    #expect(check.problems.isEmpty, "\(key): \(check.problems)")
    #expect(check.verified.count == edition.distributedFiles.count)
}

@Test(arguments: installed.indices)
func everyMotifResolvesOfflineOnlyWhenCandidatesAreAllowed(index: Int) throws {
    let (key, media) = installed[index]
    let library = try IllustrationLibrary.bundled()
    let set = IllustrationMediaSet([media])
    for motif in library.motifs(in: key, policy: .includingCandidates) {
        let reference = try library.reference(key, motif: motif.id, policy: .includingCandidates)
        #expect(library.resolve(reference, media: set).availability == .candidate)
        let resolved = library.resolve(reference, media: set, policy: .includingCandidates)
        #expect(resolved.availability == .available)
        #expect(resolved.data.map(illustrationSHA256) == reference.sha256)
    }
}
