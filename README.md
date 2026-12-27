# Swift-Illustrations

Independently versioned illustration series, editions and variants for documents.
The catalog works offline and carries no image data; each edition's media are a separate
product that a host links only when it shows that series.

**Status: package 0.1.0, no edition approved.** The catalog holds 20 editions: 16 seasonal-header editions
with 192 motifs, the Yellow River solar-term edition with 24 term artworks and its 12
Gregorian month composites, 611 curated Tabler icons and three vector ornaments. Every edition is a **candidate**: its rights and provenance review is pending, so it is
offered only to hosts that opt in with `SelectionPolicy.includingCandidates`, in review mode. An
empty default offer is therefore the correct state today. [Docs/Release.md](Docs/Release.md) says
what a package release and a media approval each decide.

## Model

| Level | Example | Identity |
| --- | --- | --- |
| Series | Botanical Watercolor | `art.seasonal-header.botanical-watercolor` |
| Edition | 1.0.0 | series ID + version; immutable once admitted |
| Motif | Snowdrops, frosted evergreens | `art.seasonal-header.botanical-watercolor.01`, stable across editions |
| Variant | `banner-3x1` | name inside the motif; the first is the default |
| File | `images/01-january.jpg` | role, media type, pixel size, byte count, SHA-256 |

A variant carries its **placement**: canvas ratio, focal point and measured safe areas, such as
the quiet region the source qualified for a title, with its tone, proof ink and minimum
contrast. These are receipts about the picture, used only on explicit opt-in; by default a
heading stays outside the artwork.

For a frame of another ratio, `motif.bestVariant(forAspect:maxDiscarded:)` picks the variant
with the smallest cover crop and reports the share discarded and the cropped pixel size; beyond
the limit (default 45 %) it returns `nil` and the host shows no artwork. Further calendar
variants (`portrait-2x3`, `banner-5x1`, print-size banners) are briefed in
[Production/VAR-R1](Production/VAR-R1/README.md).

A variant has exactly one distributed **delivery** file. Its **original** (the generated PNG
master) is recorded by digest and size only and is not distributed; `derivedFrom` links the two.
An edition's **previews** (contact sheet, title specimen, Japanese title specimen for Fuji)
carry their own captions. It is never selectable, and
`covers` lists the motifs of its tiles in reading order.

Each file says whether its properties were checked against the bytes (`evidence: bytes`) or only
taken from a source record (`evidence: recorded`), and whether it is a `candidate` or `admitted`.
An edition can only be admitted with an approved rights review.

A variant can carry optional **layers**, such as the typeset Chinese inscription plates of the
solar terms. A layer is decoration, hidden by default and never the semantic heading; two layers
may share one file where Simplified and Traditional characters agree. A composite motif, such
as a Gregorian month built from the halves of two solar terms, lists those terms with the
delivery digest it was built from (`composedOf`); a library rejects it when a source changed.
Where a source used local IDs (`01-lichun`), the motif keeps it as `sourceID`.

**Vector files** (icons, ornaments) are SVG. `viewBox` holds the exact root viewBox, and
`widthPx`/`heightPx` its extent rounded to whole units; the offline check reads both from the
file. A variant with `tint: currentColor` takes its colour from the host, as the monochrome
icons do; without it the file's paint is part of the motif and is never recoloured. Icons keep
their semantic name (`category.name`) as motif ID, the upstream name as `sourceID`, the
upstream asset ID and geometry digest per file, the source's `keywords` and `tier`
(`core`, `standard`). An entry without a filled drawing has no `filled` variant; a request for
it resolves to `variantMissing`. Two records may share one file only when both name the same
upstream asset, as ten icon drawings do under two semantic names each.

Motifs keep the source's editorial titles by language (`en`, `de`, and for solar terms
`zh-Hant`, `zh-Hans`, `zh-Latn-pinyin`) and description; the host
chooses the language and its own heading text. The calendar mapping and presentation defaults
(fit, theme, fallback), term longitudes, the rule that pairs terms with a month and inscription
placement are not part of the catalog. They stay with the host and remain readable
in the pinned source catalog.

## Products

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Illustrations.git", .upToNextMinor(from: "0.1.0"))
// target: .product(name: "IllustrationCatalog", package: "Swift-Illustrations")
```

| Product | Contents |
| --- | --- |
| `IllustrationCatalog` | Model, edition manifests (`Catalog/*.json`), offline resolution, file checks, JPEG/PNG header reader, projection to the Swift-Styles DocumentMedia provider format. No image data. |
| one per edition: `AlpineReverie`, `ArtNouveauSeasons`, `BotanicalWatercolor`, `CelestialNocturne`, `GentleWildlife`, `JapaneseSeasons`, `MediterraneanLight`, `NordicLight`, `OldAppleTree`, `PolarLights`, `SeasonalHarvest`, `TwelveFacesOfFuji`, `WoodlandBrook`, `WoodlandWhispers`, `ZodiacCelestialFigures`, `ZodiacStarlight`, `YellowRiverSolarTerms` (with the 29 inscription plates), `YellowRiverMonths` | The delivery JPEGs, the previews and any third-party notice of that edition, exposed as `<Product>.media` with its `<Product>.key`. |
| `TablerIcons` | The 869 SVG files of the 611 curated icons (611 outline, 268 filled) and the MIT license of Tabler Icons. About 3.5 MB. |
| `VectorOrnaments` | Three ornaments (oval flourish frame, botanical corner, geometric seal), each as normalized SVG with its source-faithful derivative and raw publication, and the provenance notice. |

A product carries about 4 to 12 MB of images. SwiftPM still clones the whole repository (about
140 MB of files, plus Git history) for any client, also a catalog-only one; only the linked products
end up in the app. `Scripts/check-client-media.sh` measures the second part: the model client embeds
the 1.5 MB of manifests and no image, the Botanical client adds its own 6.3 MB and nothing else.

```swift
import IllustrationCatalog
import BotanicalWatercolor

let library = try IllustrationLibrary.bundled()
let media = IllustrationMediaSet([BotanicalWatercolor.media])

// A picker stores the exact edition, variant and file digest.
let reference = try library.reference(
    BotanicalWatercolor.key, motif: "art.seasonal-header.botanical-watercolor.01", policy: .includingCandidates)

// Reopening resolves offline. Missing parts are reported, never substituted.
let resolved = library.resolve(reference, media: media, policy: .includingCandidates)
switch resolved.availability {
case .available: show(resolved.data!)
default: keepTextOnlyHeader()   // the reference stays in the document as stored
}
```

`IllustrationAvailability` distinguishes a missing series, edition, motif or variant, a candidate
the policy excludes, media that are not installed, and a file that is missing, changed or has the
wrong header. The stored reference is never rewritten.

For Swift-Styles, `DocumentMediaManifest.data(for:policy:)` writes the edition as a
`swift-styles.media-provider/1` manifest. Provider ID is the series ID and revision the edition
version, so `MediaReference` and `IllustrationReference` map one to one. Candidates are left out
unless the host opts in.

## Clients

| Client | Checks |
| --- | --- |
| [`Clients/1-ModelOnly`](Clients/1-ModelOnly) | Catalog only: browse, choose, resolve to metadata, reopen. The build must contain no image, checked by content. |
| [`Clients/2-BotanicalWatercolor`](Clients/2-BotanicalWatercolor) | Exactly one series with its real files: offline selection, missing variant, changed file, duplicate ID, reopening with the same revision, missing IDs kept. Runnable: `swift run botanical-example --review 3`; without `--review` it goes on without a picture. |
| [`Clients/3-DocumentMedia`](Clients/3-DocumentMedia) | A seasonal header, a calendar month, a Tabler icon and the vector ornaments registered as Swift-Styles `OfflineMediaProvider`s (Swift-Styles DocumentMedia contract v1, Swift-Styles 0.1.x with Swift-Color 0.2.0), with the reference adapter and an image-header content check. See [Docs/DocumentMedia.md](Docs/DocumentMedia.md). |
| [`Clients/4-ResourceDelivery`](Clients/4-ResourceDelivery) | Two editions installed on request with Swift-Styles `ResourceDelivery` instead of being linked: files, notices and a stored choice before and after. Run by `Scripts/check-delivery.sh`. See [Docs/Delivery.md](Docs/Delivery.md). |

```sh
swift test
Scripts/check-clients.sh
Scripts/check-delivery.sh
```

`swift test` includes `EditionMediaTests`, one table-driven check over all 20 media products:
every installed file matches its manifest byte for byte, notices are present and every motif
resolves offline. CI runs all of it on Linux (Swift 6.4.2 and 6.0) and macOS, and re-imports
every manifest, report and media file from the pinned source to compare.

## Documentation

- [Discovery audit](Docs/Discovery-Audit.md) of the artwork in Swift-Graphics-Design, with the
  [generated inventory report](Docs/Audit/Swift-Graphics-Design-f37d137.md)
- [Qualification reports](Docs/Qualification) per edition and item, with release blockers
- [DocumentMedia mapping](Docs/DocumentMedia.md)
- [Delivering single editions](Docs/Delivery.md) from a file server
- [Release scope](Docs/Release.md): package release and media approval
- [Expansion plan](Docs/Expansion.md) for calendar studies, icons and ornaments
- [VAR-R1 brief](Production/VAR-R1/README.md): calendar variants and print resolution (issue #6)

## Provenance

All editions come from
[Swift-Graphics-Design](https://github.com/ThorFuchs/Swift-Graphics-Design) at pinned commits,
listed in [`Tools/editions.json`](Tools/editions.json): Botanical Watercolor at `d9ffd41`
(ART-R0, unchanged since), all others at `f37d137`.
[`Tools/sync_editions.py`](Tools/sync_editions.py) runs
[`Tools/import_artwork_edition.py`](Tools/import_artwork_edition.py) for each header edition and
[`Tools/import_solar_term_edition.py`](Tools/import_solar_term_edition.py) for the solar terms: it reads the
source catalog and qualification at that commit, checks byte count, SHA-256, JPEG size and
embedded ICC profile of every delivery file, matches each preview tile to its delivery file
(`--pixel-check`, needs Pillow and NumPy), and writes the manifest, the qualification report and
the media product with byte-identical files. Existing IDs are kept exactly.

The source repository is replaced by this one and others. `Tools/RecordedSource` keeps unchanged
copies of its catalogs, qualification records and licenses, and the Git blob ID of every file under
`Assets`, `Design` and `Production`. The tools read from there and from the media folders and refuse
a file whose blob ID differs, so CI proves the origin without the old repository
([`Tools/recorded_source.py`](Tools/recorded_source.py)). Studies, prompts and production plans that
were never imported exist only in the source repository.

The artwork is AI-generated (built-in ImageGen, December 2026); prompts are recorded in the
source repository. The intended license is the repository's Apache-2.0. The two zodiac editions
also use star and constellation data under BSD-3-Clause; `LICENSE-d3-celestial.txt` ships in
their media folder, and the offline check reports it missing if it is not installed. The solar
terms also need native-language, artwork and cultural review; their inscriptions are typeset
(Songti), not calligraphy, and the font program is not distributed. Every edition stays a candidate until the maintainer's rights and provenance review.

### Icons and ornaments

The icons are the maintainer's editorial curation `curated.v1` of
[Tabler Icons](https://github.com/tabler/tabler-icons) v3.48.0 (`0239805`, MIT): the files are
the unchanged upstream SVGs, and CI checks each of them byte for byte against the public Tabler
repository at that commit (`Tools/verify_tabler_icons.py`). The ornaments are three FreeSVG
publications that FreeSVG lists as Public Domain; see
[their notice](Sources/VectorOrnaments/Media/NOTICE-ornaments.md). Both catalogs are written by
`Tools/import_vector_catalogs.py` from the maintainer's curation records, which are not public;
the manifests pin those records by digest. Line markers belong to the diagram adapter, not to
this library.

## License

Apache-2.0. See [LICENSE](LICENSE).
