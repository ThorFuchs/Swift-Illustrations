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

## 5. Later catalogs

Icons and vector ornaments (ADR 004) become further series roles with their own media
products. The model already separates role, variant and file; SVG needs a header reader and a
size policy before admission.
