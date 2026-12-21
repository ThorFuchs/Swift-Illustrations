# Using an edition through Swift-Styles DocumentMedia

Swift-Styles' `DocumentMedia` (candidate at
[`44bff36`](https://github.com/ThorFuchs/Swift-Styles/blob/44bff36ce5a94d65b93cd2ccc84f9ced8907da44/Sources/DocumentMedia/DocumentMedia.swift))
reads offline providers from a folder with `media-provider.json`. Swift-Illustrations does
not depend on Swift-Styles; the core package only writes that manifest
(`DocumentMediaManifest.data(for:policy:)`). The adapter lives in the integration client
[`Clients/3-DocumentMedia`](../Clients/3-DocumentMedia) (`IllustrationDocumentMedia`).

## Mapping

| `MediaReference` | Swift-Illustrations |
| --- | --- |
| `provider` | series ID, e.g. `art.seasonal-header.botanical-watercolor` |
| `id` | motif ID, e.g. `art.seasonal-header.botanical-watercolor.01` |
| `revision` | edition version, e.g. `1.0.0` |
| `variant` (`nil` = default) | variant name, e.g. `banner-3x1` |
| — | SHA-256 of the chosen delivery file |

`MediaReference` has no digest, so a host stores `StoredIllustration` (reference + digest).
`MediaRegistry.resolve(_ stored:)` reports whether the shown bytes are the chosen ones.

## Behaviour

- **Provider missing:** DocumentMedia reports `providerMissing`; the stored reference and
  digest stay exactly as saved.
- **Other revision installed:** DocumentMedia shows the installed revision and names it in
  `installedRevision`, while the reference keeps the revision it was chosen at. The catalog
  itself reports `editionMissing` and lists the installed editions; it never substitutes.
- **Candidates:** the manifest lists candidate editions only with `.includingCandidates`.
  DocumentMedia has no candidate state, so a production picker should register providers with
  the default policy.
- The style never names, replaces or recolors a motif.
