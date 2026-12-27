# Discovery audit · artwork in Swift-Graphics-Design

Audit of the artwork inventory that moves to Swift-Illustrations, at Swift-Graphics-Design
[`f37d137`](https://github.com/ThorFuchs/Swift-Graphics-Design/tree/f37d13760d7980f4716add0dc89656b4e5244676).
The machine-generated part with every catalog, file count, size and finding is
[Audit/Swift-Graphics-Design-f37d137.md](Audit/Swift-Graphics-Design-f37d137.md), produced by
`Tools/audit_source_inventory.py` from the record of that commit in `Tools/RecordedSource`. CI
regenerates it and fails when it drifts. The source repository is not needed for that.

## What exists

| Family | Location | Inventory | Schema | State |
| --- | --- | --- | --- | --- |
| Seasonal headers | `Assets/SeasonalHeaders/<edition>/v1` | 16 editions × 12 = **192** monthly JPEGs, 2172 × 724, sRGB ICC | `rhoe.artwork-edition.v1` (Botanical Watercolor), `v2` (15 others, per-asset title treatment) | all `candidate`, rights review required before release |
| Solar terms · Yellow River | `Assets/CalendarArt/solar-terms/yellow-river/v1` | 24 term artworks, 12 derived Gregorian months, 29 inscription PNGs for 48 records (zh-Hans reuses zh-Hant files where the glyphs agree), 3 previews | `art.solar-term-edition.v1` | `candidate` |
| Solar terms · regional studies | `Assets/CalendarArt/solar-terms/regional-landscape-studies/v0` | 6 January studies (3 regions × 2 styles) + comparison preview | `art.solar-term-regional-studies.v0` | studies only, not an edition |
| Lunar seasons | `Assets/CalendarArt/lunar-seasons/discovery-v0` | 3 specimens, 3 backgrounds, 1 animal PNG | `art.lunar-seasons-discovery.v0` | discovery, not qualified |
| Production plans | `Production/SOLAR-R3`, `Production/FEST-R0`, `Design/Artwork*` | work orders, motif tables, festival occurrences 2027–2076, schemas | — | plans; no deliverable art |
| Stickers | `Design/Stickers` | 105 files, 141 MB | — | belongs to Swift-Stickers |

## Findings

1. **Every recorded file verifies.** All files named by a catalog record are present at the
   commit with matching SHA-256, byte count, media type and pixel size; every JPEG has an
   embedded ICC profile. No ID is used in two catalogs; no delivery bytes are shared between
   editions.
2. **Previews are not digest-recorded.** 33 media files under `Assets/` are named by no catalog
   record: per edition `preview.jpg` and `title-preview.jpg` (rendered sample titles), the Fuji
   `japanese-title-preview.jpg` and the lunar `preview.jpg`. Swift-Illustrations records their
   digest itself when it imports an edition, and keeps them non-selectable.
3. **Third-party data in two editions.** Zodiac Starlight and Zodiac Celestial Figures carry
   `LICENSE-d3-celestial.txt` (© 2015 Olaf Frohn, BSD-3-Clause) for star and constellation data.
   The importer records it under `rights.notices`; the notice has to ship with those files.
4. **Originals are not distributed.** Every edition records the generated PNG masters by
   SHA-256 and byte count only. They are in no repository attached here, so their digests can
   be carried but not re-verified.
5. **Two title-area models.** v1 has one edition-wide title-safe rectangle and proof ink
   `#282D25`; v2 records a rectangle, artwork tone and proof ink per asset, with the measured
   minimum contrast in `qualification.json`. Both map to `Placement.safeAreas`.
6. **Artwork-first policy.** Since
   [Artwork-Presentation](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/f37d13760d7980f4716add0dc89656b4e5244676/Design/Artwork-Presentation.md)
   (2026-12-17), headings sit outside the art by default; title-safe data is an opt-in receipt.
   Swift-Illustrations keeps it as measured geometry, not as a layout rule.
7. **Calendar data is mixed into the art catalogs.** Month numbers, seasonal profiles,
   solar-term longitudes and lunar year boundaries are calendar semantics. They stay readable
   in the pinned sources and belong to the calendar host, not to this library.

## Consequences for Swift-Illustrations

- One manifest format (`swift-illustrations.edition/1`) covers both header schemas. The
  importer already reads all 16 editions; the Swift model decodes and validates all 192
  records without a duplicate ID (dry run, not committed).
- Solar-term and lunar material needs its own series roles (term artwork, derived month,
  inscription layer, specimen) before import; the inscription PNGs are optional layers, never
  semantic text. Done for Yellow River; the studies stay in the source (see Expansion.md).
- Production plans stay documentation. Planned motifs are not deliverable images.

See [Expansion.md](Expansion.md) for the order of work.
