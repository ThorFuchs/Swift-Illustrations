#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Import the curated icon and ornament catalogs from the maintainer's donor checkout.

The donor is a private repository, so this runs locally, never in CI, and the output never
names or links it. Everything is read from git objects at the pinned donor commit:

- `icons`: the editorial curation `curated.v1` of Tabler Icons v3.48.0 (MIT). Each entry
  becomes a motif whose ID is its semantic name (`category.name`); the Tabler name stays as
  `sourceID`, each file keeps its `TBL-…` asset ID and geometry digest. A missing filled
  variant stays missing. Files are the unchanged upstream SVGs, so CI can check them against
  the public Tabler repository at the pinned commit (Tools/verify_tabler_icons.py).
- `ornaments`: only the three curation-admitted Standard specimens of the ornament library.
  Each ships the normalized SVG as delivery file with its source-faithful static derivative
  and the raw publication as originals, chained by digest, plus the source's rights record.

For each catalog this writes the manifest, the qualification report, the media product
(`Sources/<Target>/Media`) and its Swift entry point. Output is deterministic.

    python3 Tools/import_vector_catalogs.py --donor ../donor --commit <sha> icons|ornaments [--check]
"""
import argparse
import hashlib
import json
import math
import pathlib
import re
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from sync_editions import SWIFT  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
FORMAT = "swift-illustrations.edition/1"
TABLER = "https://github.com/tabler/tabler-icons"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class Donor:
    def __init__(self, path: pathlib.Path, commit: str):
        self.path = path
        self.commit = subprocess.check_output(["git", "-C", str(path), "rev-parse", commit], text=True).strip()

    def read(self, path: str) -> bytes:
        return subprocess.check_output(["git", "-C", str(self.path), "show", f"{self.commit}:{path}"])


def svg_box(data: bytes) -> list:
    """The root viewBox; the same rule as ImageHeader.svgViewBox."""
    text = data.decode("utf-8")
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    root = re.search(r"<svg\b([^>]*)>", text, flags=re.S)
    box = re.search(r"""viewBox\s*=\s*["']([^"']+)["']""", root.group(1)) if root else None
    if not box:
        raise SystemExit("SVG without a root viewBox")
    numbers = [float(n) for n in re.split(r"[\s,]+", box.group(1).strip())]
    if len(numbers) != 4 or numbers[2] <= 0 or numbers[3] <= 0:
        raise SystemExit(f"bad viewBox {box.group(1)}")
    return numbers


def svg_file(data: bytes, role: str, path: str, **extra) -> dict:
    box = svg_box(data)
    record = {
        "role": role,
        "path": path,
        "mediaType": "image/svg+xml",
        "widthPx": math.floor(box[2] + 0.5),
        "heightPx": math.floor(box[3] + 0.5),
        "byteCount": len(data),
        "sha256": sha256(data),
        "evidence": "bytes",
        "status": "candidate",
        "viewBox": [int(n) if float(n).is_integer() else n for n in box],
    }
    record.update({k: v for k, v in extra.items() if v is not None})
    return record


def tags(entry: dict) -> list:
    literal = entry["variants"][0].get("upstream_metadata", {}).get("tags", {}).get("literal", "[]")
    return [t.strip().strip("'\"") for t in literal.strip("[]").split(",") if t.strip()]


def icons(donor: Donor) -> tuple:
    catalog_path = "resources/icons/catalog.curated.v1.json"
    catalog_bytes = donor.read(catalog_path)
    catalog = json.loads(catalog_bytes)
    upstream = catalog["upstream"]
    root = upstream["root"]
    license_bytes = donor.read(f"{root}/LICENSE")
    files, motifs = {"LICENSE-tabler.txt": license_bytes}, []
    for ordinal, entry in enumerate(catalog["entries"], start=1):
        variants = []
        for variant in entry["variants"]:
            data = donor.read(variant["source_path"])
            if len(data) != variant["source_bytes"] or sha256(data) != variant["source_sha256"]:
                raise SystemExit(f"{variant['source_path']}: bytes differ from the curation record")
            relative = variant["source_path"].removeprefix(f"{root}/icons/")
            if relative in files and not entry["source_geometry_reused_by"]:
                raise SystemExit(f"{relative}: used twice without a recorded reuse")
            files[relative] = data
            variants.append({
                "name": variant["variant"],
                "tint": "currentColor",
                "files": [svg_file(data, "delivery", relative, sourceID=variant["asset_id"],
                                   geometrySHA256=variant["geometry_sha256"])],
            })
        if variants[0]["name"] != entry["canonical_variant"]:
            raise SystemExit(f"{entry['semantic_name']}: canonical variant is not first")
        motifs.append({
            "id": entry["semantic_name"],
            "sourceID": entry["upstream_name"],
            "ordinal": ordinal,
            "titles": {"en": entry["label_en"]},
            "description": entry["label_en"],
            "variants": variants,
            "keywords": tags(entry),
            "tier": entry["ring"].lower(),
        })
    edition = {
        "format": FORMAT,
        "series": {"id": "icon.tabler", "role": "icon", "name": "Tabler Icons, curated"},
        "edition": "1.0.0",
        "status": "candidate",
        "rights": {
            "license": "MIT",
            "review": "pending",
            "note": "Unchanged Tabler Icons SVGs under the MIT License. Selection, semantic names and English labels"
            f" are the maintainer's editorial curation {catalog['catalog_version']} (SHA-256"
            f" {sha256(catalog_bytes)[:16]}…), pending release qualification: labels are not localized, optical"
            " bounds and stroke overrides are not admitted.",
            "attribution": "Tabler Icons by Paweł Kuna, MIT License",
            "notices": ["LICENSE-tabler.txt"],
        },
        "provenance": {
            "method": f"Tabler Icons {upstream['release']} originals, unchanged; maintainer curation"
            f" {catalog['catalog_version']}",
            "originalsDistributed": True,
            "source": {
                "repository": TABLER,
                "commit": upstream["revision"],
                "path": "icons",
                "catalogSHA256": sha256(catalog_bytes),
            },
            "hostOwned": ["tintColor", "strokeWidth", "opticalSize", "localizedLabels"],
        },
        "previews": [],
        "motifs": motifs,
    }
    return "tabler-icons", "TablerIcons", edition, files


def ornaments(donor: Donor) -> tuple:
    lock_path = "resources/ornaments/catalog.lock.json"
    lock_bytes = donor.read(lock_path)
    lock = json.loads(lock_bytes)
    snapshot = lock["upstream_snapshot"]
    admitted = [d for d in lock["defaults"] if d["curation_status"] == "admitted"]
    if [d["candidate_id"] for d in admitted] != ["fs-132353", "fs-45708", "fs-60061"]:
        raise SystemExit(f"unexpected admitted ornaments {[d['candidate_id'] for d in admitted]}")
    notice = donor.read("resources/ornaments/NOTICE.md")
    files, motifs, sources = {}, [], []
    for ordinal, default in enumerate(admitted, start=1):
        cid = default["candidate_id"]
        record = json.loads(donor.read(f"{snapshot}/catalog/candidates/{cid}.json"))
        if record["rights"]["status"] != "clear":
            raise SystemExit(f"{cid}: rights not clear in the source review")
        raw = record["files"]["raw"]
        working = {w["role"]: w for w in record["files"]["working"]}
        static, normalized = working["static-source-faithful"], working["normalized-local-plane"]
        if static["derived_from_sha256"] != raw["sha256"] or normalized["derived_from_sha256"] != static["sha256"]:
            raise SystemExit(f"{cid}: derivation chain broken")
        chain = []
        for item, role, name in ((normalized, "delivery", "normalized"), (static, "original", "static"),
                                 (raw, "original", "source")):
            data = donor.read(f"{snapshot}/{item['path']}")
            if len(data) != item["bytes"] or sha256(data) != item["sha256"]:
                raise SystemExit(f"{item['path']}: bytes differ from the candidate record")
            path = f"{cid}/{name}.svg"
            files[path] = data
            chain.append(svg_file(data, role, path, derivedFrom=item.get("derived_from_sha256")))
        source = record["source"]
        motifs.append({
            "id": f"ornament.{cid}",
            "sourceID": cid,
            "ordinal": ordinal,
            "titles": {"en": record["title"]},
            "description": record["disposition_reason"],
            "variants": [{"name": "vector", "files": chain}],
            "keywords": [default["category"], default["family"]],
            "tier": default["ring"].lower(),
        })
        sources.append(f"{cid}: {source['item_url']} (publisher {source['publisher']},"
                       f" creator {source['creator'] or 'unknown'})")
    files["NOTICE-ornaments.md"] = (
        "# Vector ornament provenance\n\n"
        "The three ornaments are FreeSVG publications. FreeSVG displays them as Public Domain and names\n"
        "OpenClipart as publisher; the original creators and publication dates are unknown. A dated\n"
        "internal review cleared them against archived item statements and the archived CC0 site policy.\n"
        "No independent historical or legal verification is claimed.\n\n"
        + "".join(f"- {s}\n" for s in sources)
        + "\nEach ornament ships its raw publication (`source.svg`) unchanged, the source-faithful static\n"
        "derivative (`static.svg`) and the normalized delivery file (`normalized.svg`), chained by digest.\n"
        "Paint, aspect and orientation are the source's; the white field of the seal is opaque paint.\n"
    ).encode()
    edition = {
        "format": FORMAT,
        "series": {"id": "ornament.vector", "role": "ornament", "name": "Vector ornaments"},
        "edition": "1.0.0",
        "status": "candidate",
        "rights": {
            "license": "LicenseRef-Public-Domain",
            "review": "pending",
            "note": "Public Domain as displayed by FreeSVG, site policy CC0; creators unknown. Cleared by the"
            " source's internal review only; the maintainer's rights review is required before release.",
            "attribution": "FreeSVG publications by OpenClipart",
            "notices": ["NOTICE-ornaments.md"],
        },
        "provenance": {
            "method": "Curation-admitted Standard specimens of the maintainer's ornament library"
            f" {lock['catalog_version']}; publications unchanged, derivatives source-faithful",
            "originalsDistributed": True,
            "source": {
                "repository": "maintainer ornament library (not public)",
                "commit": lock["upstream_revision"],
                "path": "catalog/candidates",
                "catalogSHA256": sha256(lock_bytes),
            },
            "hostOwned": ["placement", "scale", "textInside"],
        },
        "previews": [],
        "motifs": motifs,
    }
    # The donor's own notice is not shipped (it links internal records), only checked to exist.
    if b"Public Domain" not in notice:
        raise SystemExit("donor ornament notice does not state Public Domain")
    return "vector-ornaments", "VectorOrnaments", edition, files


def report(edition: dict, slug: str) -> str:
    lines = [
        f"# Qualification · {edition['series']['name']} {edition['edition']}",
        "",
        "Generated by `Tools/import_vector_catalogs.py` from the maintainer's donor checkout at the commit"
        " recorded in the manifest. Every distributed file was read there and checked for byte count,"
        " SHA-256 and SVG viewBox against the source record.",
        "",
        f"- Series `{edition['series']['id']}` ({edition['series']['role']}), edition `{edition['edition']}`,"
        f" status **{edition['status']}**",
        f"- License `{edition['rights']['license']}`, rights review **{edition['rights']['review']}**",
        f"- Attribution: {edition['rights']['attribution']}",
        f"- Notices shipped: {', '.join(edition['rights']['notices'])}",
        f"- Host-owned: {', '.join(edition['provenance']['hostOwned'])}",
        "",
    ]
    variants = [v["name"] for m in edition["motifs"] for v in m["variants"]]
    lines.append(f"{len(edition['motifs'])} motifs, {len(variants)} variants"
                 + "".join(f", {variants.count(n)} {n}" for n in sorted(set(variants))) + ".")
    lines += ["", "| ID | Source ID | Tier | Title (en) | Variants | Files (SHA-256) |", "| --- | --- | --- | --- | --- | --- |"]
    for m in edition["motifs"]:
        files = "<br>".join(f"`{f['path']}` `{f['sha256'][:12]}…`" for v in m["variants"] for f in v["files"])
        lines.append(f"| `{m['id']}` | {m['sourceID']} | {m['tier']} | {m['titles']['en']} |"
                     f" {', '.join(v['name'] for v in m['variants'])} | {files} |")
    lines += ["", "## Release blockers", "", "- Rights and provenance review by the repository maintainer."]
    if edition["series"]["role"] == "icon":
        lines += ["- English labels are editorial; localization and accessibility semantics are not qualified.",
                  "- Optical bounds, centers and stroke overrides are measured in the source but not admitted.",
                  "- Entries without a filled source have no filled variant; none is synthesized.",
                  "- Ten files serve two semantic names each, as the curation records (`source_geometry_reused_by`)."]
    else:
        lines += ["- Creators and original publication dates are unknown; Public Domain rests on the publisher's"
                  " statement and the archived site policy.",
                  "- Placement, anchors and text inside frames or seals are not part of the catalog."]
    lines.append("")
    return "\n".join(lines)


def write(path: pathlib.Path, data: bytes, check: bool, changed: list) -> None:
    if path.exists() and path.read_bytes() == data:
        return
    changed.append(str(path.relative_to(ROOT)))
    if not check:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--donor", required=True, type=pathlib.Path)
    parser.add_argument("--commit", required=True)
    parser.add_argument("catalog", choices=["icons", "ornaments"])
    parser.add_argument("--check", action="store_true", help="fail instead of writing when output differs")
    args = parser.parse_args()
    donor = Donor(args.donor, args.commit)
    slug, target, edition, files = (icons if args.catalog == "icons" else ornaments)(donor)

    changed: list = []
    manifest = json.dumps(edition, indent=2, ensure_ascii=False) + "\n"
    write(ROOT / "Sources/IllustrationCatalog/Catalog" / f"{slug}-1.0.0.json", manifest.encode(), args.check, changed)
    write(ROOT / "Docs/Qualification" / f"{slug}-1.0.0.md", report(edition, slug).encode(), args.check, changed)
    media = ROOT / "Sources" / target / "Media"
    for path, data in sorted(files.items()):
        write(media / path, data, args.check, changed)
    count = sum(len(v["files"]) for m in edition["motifs"] for v in m["variants"])
    summary = f"{count} SVG files" + (" and the license notice" if args.catalog == "icons" else " and the provenance notice")
    if args.catalog == "icons":
        origin = (f"Tabler Icons ({TABLER}) at `{edition['provenance']['source']['commit'][:7]}`, unchanged;"
                  " MIT License in `LICENSE-tabler.txt`")
    else:
        origin = "FreeSVG publications, unchanged, with source-faithful derivatives; see `NOTICE-ornaments.md`"
    readme = (f"# {edition['series']['name']} {edition['edition']} media\n\n"
              f"{summary[0].upper() + summary[1:]}: {origin}.\n"
              "Written by `Tools/import_vector_catalogs.py`. The edition is a candidate: rights and provenance\n"
              "review is pending.\n")
    write(media / "README.md", readme.encode(), args.check, changed)
    swift = SWIFT.format(name=edition["series"]["name"], version=edition["edition"], target=target,
                         summary=summary, series=edition["series"]["id"])
    swift = swift.replace("Generated by Tools/sync_editions.py", "Generated by Tools/import_vector_catalogs.py")
    swift = swift.replace("holding `images/` and the previews", "holding the SVG files")
    write(ROOT / "Sources" / target / f"{target}.swift", swift.encode(), args.check, changed)
    wanted = {str(p) for p in files} | {"README.md"}
    stale = [p for p in media.rglob("*") if p.is_file() and p.relative_to(media).as_posix() not in wanted]
    if stale:
        raise SystemExit(f"{target}: files not in the manifest: {[p.name for p in stale]}")
    if args.check and changed:
        print("differs from a fresh import: " + ", ".join(changed), file=sys.stderr)
        return 1
    print(f"{target}: {len(edition['motifs'])} motifs, {count} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
