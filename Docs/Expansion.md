# Expansion plan · from one edition to the full inventory

Botanical Watercolor 1.0.0 is the first vertical slice. The rest follows only after that slice
is green on Linux and macOS, in this order.

## 1. Remaining 15 seasonal-header editions (180 headers)

Ready:

- `Tools/import_artwork_edition.py` reads both source schemas (`rhoe.artwork-edition.v1` and
  `v2`). A dry run at Swift-Graphics-Design `f37d137` imports all 16 editions, and the Swift
  model decodes and validates all 192 records with no duplicate ID.
- Per-asset title areas, tones, proof inks and measured contrast map to `Placement.safeAreas`.
- `LICENSE-d3-celestial.txt` of the two zodiac editions is recorded under `rights.notices`.
- `--pixel-check` finds the tiles of any two-column contact sheet: all 31 previews of the 16
  editions (`preview.jpg`, `title-preview.jpg`, the Fuji `japanese-title-preview.jpg`) map
  to their twelve delivery files in reading order and are recorded as non-selectable previews.

Still to do, per edition:

1. Add `Sources/IllustrationCatalog/Catalog/<edition>-1.0.0.json`, a media target
   `Sources/<Edition>/Media` and a product, copy the third-party notice next to the files.
2. Extend the per-item qualification report, the provenance CI job and client 2's pattern
   (one client per edition is not needed; one table-driven test over all media products is).

Open decision before step 2: every SwiftPM consumer clones the whole repository, also for the
catalog product. The other 15 editions add about 100 MB of delivery JPEGs and about 20 MB of previews. Keeping it in one repository follows ADR 004;
the alternative is a media-only tag or release asset per edition, which SwiftPM cannot select by
product.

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
