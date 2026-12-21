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

Needs new series roles before import: term artwork, derived Gregorian month, inscription layer
(optional, never semantic text) and discovery specimen. The lunar set is a discovery, not a
qualified edition; it stays a candidate series. Calendar semantics (term longitudes, lunar year
boundaries, festival dates) remain with the calendar host.

## 3. Release gates for any edition

- Maintainer rights and provenance review; then `rights.review = approved` and status
  `admitted` in a new manifest commit.
- Third-party notices shipped with the media.
- Host-side layout, contrast and accessibility checks when the opt-in title area is used.

## 4. Later catalogs

Icons and vector ornaments (ADR 004) become further series roles with their own media
products. The model already separates role, variant and file; SVG needs a header reader and a
size policy before admission.
