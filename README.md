# Swift-Illustrations

Independently versioned illustration series, editions and variants for documents.
The catalog works offline and carries no image data; each edition's media are a separate
product that a host links only when it shows that series.

**Status: development, no release.** The first edition, Botanical Watercolor 1.0.0, is a
**candidate**: its rights and provenance review is pending, so it is offered only to hosts that
opt in with `SelectionPolicy.includingCandidates`.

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

A variant has exactly one distributed **delivery** file. Its **original** (the generated PNG
master) is recorded by digest and size only and is not distributed; `derivedFrom` links the two.
The edition **preview** is a contact sheet with its own captions. It is never selectable, and
`covers` lists the motifs of its tiles in reading order.

Each file says whether its properties were checked against the bytes (`evidence: bytes`) or only
taken from a source record (`evidence: recorded`), and whether it is a `candidate` or `admitted`.
An edition can only be admitted with an approved rights review.

Motifs keep the source's editorial titles by language (`en`, `de`) and description; the host
chooses the language and its own heading text. The calendar mapping and presentation defaults
(fit, theme, fallback) are not part of the catalog. They stay with the host and remain readable
in the pinned source catalog.

## Products

| Product | Contents |
| --- | --- |
| `IllustrationCatalog` | Model, edition manifests (`Catalog/*.json`), offline resolution, file checks, JPEG/PNG header reader, projection to the Swift-Styles DocumentMedia provider format. No image data. |
| `BotanicalWatercolor` | The twelve delivery JPEGs and the contact sheet of Botanical Watercolor 1.0.0, exposed as `BotanicalWatercolor.media`. |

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
| [`Clients/1-ModelOnly`](Clients/1-ModelOnly) | Catalog only: browse, choose, resolve to metadata, reopen. The build must contain no image file. |
| [`Clients/2-BotanicalWatercolor`](Clients/2-BotanicalWatercolor) | Exactly one series with its real files: offline selection, missing variant, changed file, duplicate ID, reopening with the same revision, missing IDs kept. Runnable: `swift run botanical-example 3`. |
| [`Clients/3-DocumentMedia`](Clients/3-DocumentMedia) | The edition registered as a Swift-Styles `OfflineMediaProvider` (Swift-Styles DocumentMedia contract v1, pinned at `18fa8ce`), with the reference adapter and an image-header content check. See [Docs/DocumentMedia.md](Docs/DocumentMedia.md). |

```sh
swift test
Scripts/check-clients.sh
```

CI runs both on Linux (Swift 6.4.2 and 6.0) and macOS, and re-imports the manifest from its
pinned source to compare.

## Documentation

- [Discovery audit](Docs/Discovery-Audit.md) of the artwork in Swift-Graphics-Design, with the
  [generated inventory report](Docs/Audit/Swift-Graphics-Design-f37d137.md)
- [Qualification report](Docs/Qualification/botanical-watercolor-1.0.0.md) per item, with release blockers
- [DocumentMedia mapping](Docs/DocumentMedia.md)
- [Expansion plan](Docs/Expansion.md) for the other 15 editions, calendar studies, icons and ornaments

## Provenance

Botanical Watercolor 1.0.0 comes from
[Swift-Graphics-Design at d9ffd41](https://github.com/ThorFuchs/Swift-Graphics-Design/tree/d9ffd4192cd54e6f4bfc2b68f0223b368e38b221/Assets/SeasonalHeaders/botanical-watercolor/v1)
(ART-R0). [`Tools/import_artwork_edition.py`](Tools/import_artwork_edition.py) reads the source
catalog and qualification at that commit, checks byte count, SHA-256, JPEG size and embedded ICC
profile of every delivery file, matches each preview tile to its delivery file
(`--pixel-check`, needs Pillow), writes the manifest and, with `--report`, the per-item
qualification report. Existing IDs are kept exactly. The
media files in `Sources/BotanicalWatercolor/Media` are byte-identical to the source.

The artwork is AI-generated (built-in ImageGen, 2026-12-16); prompts are recorded in the source
repository. The intended license is the repository's Apache-2.0. The edition stays a candidate
until the maintainer's rights and provenance review.

The other fifteen candidate editions of the source (180 further headers) follow after this
first edition has been compared in the clients above; see the [expansion plan](Docs/Expansion.md).

## License

Apache-2.0. See [LICENSE](LICENSE).
