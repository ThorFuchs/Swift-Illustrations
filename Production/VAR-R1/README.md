# VAR-R1 · Calendar variants for the monthly motifs

Brief for [issue #6](https://github.com/ThorFuchs/Swift-Illustrations/issues/6): more aspect
ratios and print resolution for the seasonal-header editions, so that Swift-Temporal-Graphics can
fill every image zone of a calendar sheet with at most 40 % cover crop.

Status: **brief**. No image of this brief exists yet. This folder holds what a generation session
needs, and the repository holds the checks that a delivery has to pass.

## Variants

[`variants.json`](variants.json) is the machine-readable form of the table in the issue.

| Variant | Ratio | Covers by crop | Print minimum (300 dpi, A3) | Screen minimum | Priority |
| --- | --- | --- | --- | --- | --- |
| `banner-3x1` (exists) | 3:1 | 2:1 (33 %), 4:1 (25 %), 5:1 (40 %) | 3600 × 1200 | 2172 × 724 (1.0.0) | high: print resolution |
| `portrait-2x3` | 2:3 | 3:4 (11 %), 1:1 (33 %) | 1600 × 2400 | 1024 × 1536 | high: side picture |
| `banner-5x1` | 5:1 | 7:1 (29 %), 4:1 (20 %) | 3600 × 720 | 2400 × 480 | medium: flat bands, stage 3c |
| `square-1x1` (optional) | 1:1 | 3:4 (25 %) | 2000 × 2000 | 1200 × 1200 | low: year tiles |

`IllustrationCatalog` can now answer the zone question for a host:
`motif.bestVariant(forAspect:maxDiscarded:)` returns the variant with the smallest cover crop and
the cropped pixel size, or `nil` beyond the limit (default 0.45, the recomposition limit of the
calendar). With only `banner-3x1`, a 2:3, 3:4, 1:1 or 7:1 zone gets `nil`, which is the
`artworkDoesNotFit` case of the calendar.

## Rules for the new pictures

- **Recompose, never crop.** Same month, same motif, same style as the edition's banner, painted
  for the new canvas. A crop or extension of the banner is no variant;
  `Tools/check_variant_delivery.py` fails a full-height crop of the reference banner.
- **Portrait and square:** subject centred and whole inside the central square (y 0.17–0.83), so
  1:1 keeps it; colour runs off every edge; no one-sided paper vignette; no title space, because
  the heading sits outside the picture. No placement `safeAreas`.
- **5:1:** mass at both outer edges like the 3:1 banner, quiet middle; nothing important in the
  top or bottom 10 %. A title `safeArea` is measured on the delivered file.
- **Landscapes get their own portrait** (a mountain in portrait, polar light over one peak), not
  a crop of the banner.
- **Data path as today:** delivery JPEG quality 92, 4:4:4, embedded sRGB ICC; the generated PNG
  master is recorded by SHA-256 only and not committed; `evidence: bytes`; status `candidate`
  until the rights review. Each variant gets a `focalPoint`, measured on the delivered picture.
- **Prompts are provenance.** Record the verbatim prompt, the reference digests, the generated
  master digest and the upscale step (see Resolution) of every accepted picture in
  `records/<edition>-<variant>.json`.

## Resolution

The 1.0.0 banners were generated at 2172 × 724. A generator at the same budget gives about
1024 × 1536 for 2:3, which meets the screen minimum but not print.

**Decision (maintainer, 2026-12-21): generate at the largest size the generator offers, then
upscale.** The upscale is its own recorded step:

- generated PNG master: SHA-256, size, prompt (not committed);
- upscaled PNG master: SHA-256, size, upscaler name and version, scale factor (not committed);
- delivery JPEG encoded from the upscaled master: `derivedFrom` is the upscaled master's digest,
  and the record links that master to the generated one.

The upscale only enlarges: no repainting, outpainting, recomposition or added detail beyond
what the upscaler infers from the picture. The check tool reports both targets:
`--target screen` for the review of the generated pictures, `--target print` (default) for the
upscaled deliveries that enter the release.

## Order

1. **Pilot: `portrait-2x3` for Gentle Wildlife** (motif-centred and already tried in the
   calendar). [`jobs.json`](jobs.json) holds the 12 jobs with prompts; the banner of the same
   month is the only reference, for subject and style. The maintainer accepts the pilot in the
   calendar.
2. `portrait-2x3` for the other 15 editions, landscapes with their own compositions. Jobs are
   written per edition after the pilot, using what the pilot review changed.
3. `banner-3x1` at print resolution for all editions, as new files of edition 1.1.0; the 1.0.0
   bytes stay untouched.
4. `banner-5x1` last. `square-1x1` only if 1:1 from 2:3 does not hold for year tiles.

## Intake

Delivered files go to the `outputPath` of their job, inside the edition's media product.

```sh
python3 Tools/check_variant_delivery.py Production/VAR-R1/jobs.json --target screen > report.json
```

The report lists digest, size, colour profile and edge measurements per job; failures (missing,
wrong ratio, no sRGB, below the minimum, a crop of the banner) exit 1, composition hints are
warnings for the review. After acceptance, the edition moves to **1.1.0**: a new manifest with
the added variant next to `banner-3x1`, the 1.0.0 manifest unchanged, so a document that pinned
1.0.0 keeps resolving. `banner-3x1` stays the first and default variant.
