# Using an edition through Swift-Styles DocumentMedia

Swift-Styles' `DocumentMedia` (contract version 1 at
[`0943f07`](https://github.com/ThorFuchs/Swift-Styles/blob/0943f077de7a445ade621cc8d240355e854bcd0a/Docs/DocumentMedia.md))
reads offline providers from a folder with `media-provider.json`. Swift-Illustrations does not
depend on Swift-Styles. The core package only writes that manifest
(`DocumentMediaManifest.data(for:policy:)`). The adapter lives in the integration client
[`Clients/3-DocumentMedia`](../Clients/3-DocumentMedia) (`IllustrationDocumentMedia`).

## Manifest

| DocumentMedia field | Written from |
| --- | --- |
| `provider` | series ID, e.g. `art.seasonal-header.botanical-watercolor` |
| `revision`, item `version` | edition version, e.g. `1.0.0` |
| `catalogRevision` | edition version + source commit, e.g. `1.0.0+d9ffd41` |
| item `id` | motif ID, e.g. `art.seasonal-header.botanical-watercolor.01` |
| item `title`, `accessibilityLabel` | English editorial title, editorial description |
| item `keywords` | motif keywords, where the source has them (icons: the upstream tags) |
| item `status` | `admitted` only when the edition and file are admitted, else `candidate` |
| item `license`, `provenance` | rights license; method, source repository, path and commit |
| variant `name`, `file`, `sha256`, `mediaType`, `width`, `height`, `bytes` | delivery file, `role: "original"` |

With the default policy candidates are left out entirely, which is also safe for readers of
the first DocumentMedia version (they ignore `status`). The adapter does the same:
`register(_:media:)` lists admitted motifs only. A review host calls
`register(_:media:policy: .includingCandidates)`; candidates are then written with their status, and
the registry's `admitting` still decides whether they are shown. Both steps are needed.

## Stored selection

`MediaRegistry.select(provider:item:variant:)` stores provider, ID, revision, variant,
`resourceRevision` (edition version), `catalogRevision` and the delivery file's `sha256`.
`IllustrationReference(_ media:)` and `MediaReference(_ reference:)` convert one into the other.

## Behaviour (tested in client 3)

- **Production:** the provider lists nothing while no edition is admitted. That is a valid state:
  the offer is empty, a stored reference is kept and reported as `itemMissing`.
- **Candidates:** registered in review mode but not admitted by the registry, they are
  `notAdmitted(.candidate)` with no search hits; visible with `admitting: [.admitted, .candidate]`.
- **Theme change:** neither the reference nor the bytes change, and no file is read. The style has no
  access to the selection.
- **Offline reopen:** the saved document resolves to the same bytes once the provider is there again.
- **Provider missing:** `providerMissing`; the stored reference stays as saved.
- **Other edition stored:** `revisionUnavailable(stored:installed:)`; the catalog reports
  `editionMissing`. Nothing is substituted.
- **Motif or variant gone:** `itemMissing`, `variantMissing`.
- **Changed manifest:** `selectionChanged` when the manifest lists other bytes than the stored
  digest.
- **Changed or missing file:** `digestMismatch`, `fileMissing`; reinstalling the matching file
  restores `available` for the same reference.
- **Content check:** `MediaRegistry.illustrations(admitting:)` reads the image header; a media
  type or pixel size that differs from the manifest is `invalidContent`.
- The style never names, replaces or recolors a motif.

## Icons and ornaments

The optional `TablerIcons` (`icon.tabler`) and `VectorOrnaments` (`ornament.vector`) products
register through the same adapter; there is no separate icon provider contract. Client 3 covers
them in `VectorCatalogInteropTests`, and in `RepresentativeMediaTests` together with a seasonal header
and a calendar month:

- **Default selection:** no candidates; the candidate view lists all 611 icons and 3 ornaments.
- **Missing filled icon:** `variantMissing("filled")`; no other drawing stands in.
- **Shared file:** `actions.save` and `devices.floppyDisk` store the same digest under their
  own IDs, and both IDs survive the round trip to `IllustrationReference`.
- **Digest:** a changed SVG is `digestMismatch`.
- **Provider missing:** the stored icon or ornament reference stays as saved.
- **Geometry:** the delivered SVG has the exact `viewBox` the catalog records.
- **Own paint:** the fill, stroke and style values of each ornament equal those of its unchanged
  publication. Ornaments have no `tint`; the seal is delivered as `normalized.svg` with its
  white ground. Raw and static files stay provenance records and are never selected, also
  when the delivery file is missing (`fileMissing`).

Contract version 1 carries `image/svg+xml` with `width`/`height` as the rounded viewBox extent.
It has no field yet for the full `viewBox` (origin included) or for `tint`; both stay in the
catalog (`IllustrationFile.viewBox`, `Variant.tint`). A generic renderer needs them as optional
DocumentMedia metadata, added in Swift-Styles together with the export and a read-back test.
