# Expansion plan · from one edition to the full inventory

Botanical Watercolor 1.0.0 was the first vertical slice. After it was green on Linux and macOS,
the remaining material follows in this order## 1. Remaining 15 seasonal-header editions (180 headers) · done

All 16 editions are imported as candidates. The maintainer chose to keep their media in this
repository (one product per edition, about 125 MB in all), accepting that every SwiftPM client
clones it.

- `Tools/editions.json` lists each edition with its source path, pinned commit and product.
  `Tools/sync_editions.py` writes the manifests, the qualification reports and the media
  products from the pinned git objects; CI re-runs it with `--pixel-check` and fails on any
  difference. `Package.swift` lists the same products and the script checks the list.
- `EditionMediaTests` checks every media product against its manifest and resolves every motif
  offline.
- The zodiac editions ship `LICENSE-d3-celestial.txt` with their files; `Edition.check` reports a
  missing notice.
- Not imported (production records that stay in the source): Fuji's `japanese-titles.json`,
  the zodiac `constellation-layouts.json` and `figurative-provenance.json`, and every
  `prompts.md`. The manifests pin them by source path and commit.

.

## 2. Solar-term and lunar material

Yellow River Seasons 1.0.0 (`art.solar-term-edition.v1`) is imported as two candidate editions,
both from Swift-Graphics-Design `f37d137` by `Tools/import_solar_term_edition.py`:

- `solar-terms.yellow-river` (role `solar-term.artwork`): the 24 term artworks. Source IDs stay
  as `sourceID`; titles keep en, de, zh-Hant, zh-Hans and pinyin. The 29 typeset inscription
  plates are layers, hidden by default (48 records, zh-Hans sharing the zh-Hant file where the
  characters agree). The term contact sheet is pixel-matched; the inscription specimen shows
  compositions, not single tiles, so it covers no motif.
- `solar-terms.yellow-river.months` (role `solar-term.gregorian-month`): the 12 month
  composites. Each names its left and right term with the delivery digest; the importer checks
  the digests against the term edition and the library checks them again.

Not imported, as the source itself marks them as no edition:

- `solar-terms/regional-landscape-studies/v0`: six January studies (3 regions × 2 styles). The
  source forbids choosing a regional variant by ethnicity or locale; a regional series needs a
  qualified edition and a selection rule owned by the host first.
- `lunar-seasons/discovery-v0`: three Fire Horse specimens, backgrounds and one animal plate,
  a non-production design discovery with art, language, cultural, rights and calendar review
  open. Once qualified, its animal plate maps to a layer and its specimens to composites.

Calendar semantics (term longitudes, seasons, the month pairing rule, lunar year boundaries,
festival dates) remain with the calendar host.

## 3. Release gates for any edition

- Maintainer rights and provenance review; then `rights.review = approved` and status
  `admitted` in a new manifest commit.
- Third-party notices shipped with the media.
- Host-side layout, contrast and accessibility checks when the opt-in title area is used.

## 4. Calendar variants (issue #6)

Calendar zones need 2:3, 5:1 and print-size 3:1 renditions of each monthly motif, composed for
their canvas. [Production/VAR-R1](../Production/VAR-R1/README.md) holds the variant profiles,
the pilot jobs (`portrait-2x3` for Gentle Wildlife) and the order of the later waves;
`Tools/check_variant_delivery.py` checks a delivery before intake. Accepted variants enter an
edition as version 1.1.0; 1.0.0 stays unchanged.

## 5. Icons and vector ornaments · imported as candidates

Two further series with their own media products, taken over from the maintainer's curation
records rather than built anew:

- `icon.tabler` (`TablerIcons`): the 611 curated Tabler Icons v3.48.0 entries in 33 categories
  (157 core, 454 standard), 611 outline and 268 filled variants, 869 unchanged SVG files. No
  filled variant is synthesized for the 343 entries without one. Labels are editorial English;
  localization, optical bounds and stroke overrides are not admitted.
- `ornament.vector` (`VectorOrnaments`): only the three curation-admitted ornaments
  (`fs-132353` oval frame, `fs-45708` corner, `fs-60061` seal). The other candidates of the
  ornament library are not imported; neither are the 103 font-bound ornaments of Swift-Fonts.

Not here: line markers (diagram adapter), colour emoji, symbol fonts and flags. Open questions
on naming against the consuming host, the DocumentMedia projection of tintable SVG and the
ornament rights are with the platform architecture review; the answers can change the
manifests before admission, not the files.
