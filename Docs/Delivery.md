# Delivering single editions

A host can link an edition's media product, or fetch the edition while it runs. Both end in the same
`DirectoryMedia`, checked against the same manifest. A linked product costs 4 to 12 MB of app size.

## Index

`IllustrationDelivery.index` is a JSON file in `IllustrationCatalog` (`resource-index/1`, the format of
`ResourceDelivery` in Swift-Styles). It lists **only admitted editions**, one pack per edition version,
with images, inscription layers, previews and licence files: path, size, SHA-256 and role. No edition is
admitted yet, so the list is empty and a host has nothing to offer. That is a valid state.

A file's address is `<base>/files/<sha256>/<file name>`. The base is the host's setting and is
written neither here nor in a document. This package downloads nothing.

```swift
let index = try ResourceIndex(data: Data(contentsOf: IllustrationDelivery.index))
let pack = index.pack(edition.key.deliveryPackID)!     // show title, size and licence first

// Only after the person asked for it:
let installed = try await store.install(pack, provider: index.provider, from: source)
media.register(DirectoryMedia(edition.key, directory: installed.directory))
```

A stored `IllustrationReference` doesn't change when its edition is loaded or removed. A loaded candidate
stays hidden unless the host asks for candidates (`SelectionPolicy.includingCandidates`).

The icons and ornaments aren't listed. They are small and stay linked products.

## Admitting an edition

The review itself is described in [Release.md](Release.md). Once the manifest says `admitted` for the
edition and all its files:

```sh
python3 Tools/build_delivery_index.py build      # writes the index
python3 Tools/build_delivery_index.py verify     # in CI
python3 Tools/build_delivery_index.py export <directory>
```

`build` stops if a file of an admitted edition is still a candidate, differs from its manifest or
has no licence file. `export` lays out the unchanged files and uploads nothing. The upload and the
check of the public address are shared with Swift-Fonts (`Tools/upload_delivery.sh`,
`Tools/check_delivery.py --index … --license Apache-2.0`, described in its `Docs/Delivery.md`).

Editions keep their address and stay listed when a newer version of the series appears, because
documents store the edition version and the digest.

## Check

`Scripts/check-delivery.sh` lays out two candidates in a local folder (`review`), installs them into an
empty store with Swift-Styles' `ResourceDelivery` and resolves a stored choice before and after. Never put
a `review` folder on a public server.
