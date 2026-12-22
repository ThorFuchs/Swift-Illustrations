# Release scope

A package release and a media approval are separate decisions. A tag says that the model, the
manifests and the adapter contract are ready to depend on. It approves no picture.

| | Package | Media |
| --- | --- | --- |
| Decides | Maintainer, by tagging a commit | Maintainer, per edition, in its manifest (`status`, `rights.review`) |
| Gate | CI on Linux and macOS, clients, compatible dependencies | Rights and provenance review; for solar terms also language, artwork and cultural review |
| State | Candidate, no tag | **0 of 20** editions admitted |

The 20 catalog editions are 20 candidates, not 20 production releases. With the default
`SelectionPolicy.admittedOnly` every edition offers nothing, `reference` throws `.candidate`, and a
stored reference resolves to `.candidate` without bytes. That is valid behaviour: a host goes on
without artwork and keeps the reference. `SelectionPolicy.includingCandidates` belongs in review
builds and tests, where the host names it.

## Supported products

- `IllustrationCatalog`: model and manifests, no images, no dependency.
- One media product per edition, linked only where a host shows that edition.
- `Clients/3-DocumentMedia` is a reference adapter for Swift-Styles, not a product.

## Tested with

| | Commit |
| --- | --- |
| Swift-Styles DocumentMedia contract v1 | `0943f07` (main, successor of `1607c11`) |
| Swift-Color, through Swift-Styles | 0.2.0 |
| Swift | 6.4.2 and 6.0 on Linux, Xcode 27.2 on macOS (client 3 needs 6.1 or later) |

## Before a tag

Swift-Styles has no tag. When it has one, `Clients/3-DocumentMedia` moves from the commit to a version
range and its `Package.resolved` is refreshed. The products do not depend on Swift-Styles, so this
blocks the adapter's qualification, not `IllustrationCatalog`.

Out of scope here: the original catalogue work (#1) and further aspect ratios (#6).
