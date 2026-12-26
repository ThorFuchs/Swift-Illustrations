#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Build or verify the delivery index, and lay out the files it names for a file server.

The index (`resource-index/1`, the format of Swift-Styles' ResourceDelivery) lists each admitted
edition as one pack a host can fetch on its own: images, layers, previews and notices with path,
size and SHA-256. It names no server; a file's address is `<base>/files/<sha256>/<file name>`.
Candidates are left out, so the index is empty while no edition is admitted.

    python3 Tools/build_delivery_index.py build
    python3 Tools/build_delivery_index.py verify
    python3 Tools/build_delivery_index.py export <directory>
    python3 Tools/build_delivery_index.py review <directory> [--edition <pack id> ...]

`export` copies the unchanged files of admitted editions and uploads nothing. `review` writes an
index with candidates and their files into a folder for a local test, never for a public server.
Icons and ornaments are small and stay linked products; they are not listed.
"""
import argparse
import hashlib
import json
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCES = ROOT / "Sources"
CATALOG = SOURCES / "IllustrationCatalog/Catalog"
INDEX = SOURCES / "IllustrationCatalog/delivery-index.json"
FORMAT = "resource-index/1"


def stop(message):
    raise SystemExit(f"delivery index FAIL: {message}")


def entry(source, path, role):
    if not source.is_file():
        stop(f"{source.relative_to(ROOT)} is missing")
    data = source.read_bytes()
    return {"path": path, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data), "role": role}


def distributed(edition):
    """Every shipped file once: delivery files, layers and previews, as in `Edition.distributedFiles`."""
    variants = [v for m in edition["motifs"] for v in m["variants"]]
    files = [f for v in variants for f in v["files"] if f.get("distributed", "path" in f)]
    files += [layer["file"] for v in variants for layer in v.get("layers", [])]
    files += [p["file"] for p in edition["previews"]]
    return list({f["path"]: f for f in files}.values())


def packs(candidates=False):
    """The packs and, for each of their files, where its bytes lie in this repository."""
    result, places = [], {}
    for item in json.loads((ROOT / "Tools/editions.json").read_text(encoding="utf-8"))["editions"]:
        for manifest in sorted(CATALOG.glob(f"{item['slug']}-[0-9]*.json")):
            edition = json.loads(manifest.read_text(encoding="utf-8"))
            name = f"{edition['series']['id']}-{edition['edition']}"
            rights = edition["rights"]
            if edition["status"] != "admitted" and not candidates:
                continue
            media = SOURCES / item["target"] / "Media"
            files = []
            for file in distributed(edition):
                if file["status"] != "admitted" and not candidates:
                    stop(f"{name} is admitted, but {file['path']} is not")
                found = entry(media / file["path"], file["path"], "preview" if file["role"] == "preview" else "image")
                if (found["sha256"], found["bytes"]) != (file["sha256"], file["byteCount"]):
                    stop(f"{name}: {file['path']} differs from the manifest")
                files.append(found)
                places[name, file["path"]] = media / file["path"]
            for notice in rights.get("notices", []):
                files.append(entry(media / notice, notice, "notice"))
                places[name, notice] = media / notice
            if rights["license"] == "Apache-2.0":
                files.append(entry(ROOT / "LICENSE", "LICENSE.txt", "notice"))
                places[name, "LICENSE.txt"] = ROOT / "LICENSE"
            if not any(f["role"] == "notice" for f in files):
                stop(f"{name} has no licence file for {rights['license']}")
            result.append({
                "id": name, "title": edition["series"]["name"], "group": edition["series"]["id"],
                "version": edition["edition"], "license": rights["license"], "files": files,
            })
    result.sort(key=lambda p: p["id"])
    return result, places


def text(listed):
    value = {"format": FORMAT, "provider": "swift-illustrations", "packs": listed}
    return json.dumps(value, indent=1, ensure_ascii=False) + "\n"


def summary(listed):
    files = [f for p in listed for f in p["files"]]
    return f"{len(listed)} editions, {len(files)} files, {sum(f['bytes'] for f in files)} bytes"


def lay_out(target, listed, places):
    for pack in listed:
        for file in pack["files"]:
            out = target / "files" / file["sha256"] / file["path"].rsplit("/", 1)[-1]
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(places[pack["id"], file["path"]], out)


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("build")
    commands.add_parser("verify")
    commands.add_parser("export").add_argument("directory", type=pathlib.Path)
    review = commands.add_parser("review")
    review.add_argument("directory", type=pathlib.Path)
    review.add_argument("--edition", action="append", default=[])
    args = parser.parse_args()

    listed, places = packs(candidates=args.command == "review")
    if args.command == "build":
        INDEX.write_text(text(listed), encoding="utf-8")
    elif args.command == "review":
        if unknown := set(args.edition) - {p["id"] for p in listed}:
            stop(f"unknown editions {sorted(unknown)}")
        listed = [p for p in listed if not args.edition or p["id"] in args.edition]
        lay_out(args.directory, listed, places)
        (args.directory / "review-index.json").write_text(text(listed), encoding="utf-8")
    else:
        if not INDEX.is_file() or INDEX.read_text(encoding="utf-8") != text(listed):
            stop("stale against the catalog, run build")
        if args.command == "export":
            lay_out(args.directory, listed, places)
    print(f"delivery index {args.command} PASS: {summary(listed)}")


if __name__ == "__main__":
    sys.exit(main())
