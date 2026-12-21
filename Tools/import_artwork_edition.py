#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Import one Swift-Graphics-Design artwork edition into the Swift-Illustrations format.

Reads the edition's catalog.json and qualification.json from a Swift-Graphics-Design
checkout at a pinned commit, checks every delivery file (byte count, SHA-256, JPEG
dimensions, embedded ICC profile) and writes `swift-illustrations.edition/1` JSON.

Existing IDs, editorial titles, descriptions, provenance, measured safe areas (title-safe
rectangle, tone, proof ink and its minimum contrast), focal point, aspect ratio, source and
delivery digests, sizes and the license review status are kept. The calendar mapping and
presentation defaults (fit, theme, fallback) are not imported: they stay with the host and
remain readable in the source catalog, which the output pins by commit and digest.

Both source schemas are read: rhoe.artwork-edition.v1 (one edition-wide title-safe area)
and rhoe.artwork-edition.v2 (per-asset title treatment).

    python3 Tools/import_artwork_edition.py --source ../Swift-Graphics-Design \
        --edition Assets/SeasonalHeaders/botanical-watercolor/v1 --commit <sha> \
        [--check FILE] [--pixel-check] [--report FILE]

--check compares with an existing file instead of printing. --pixel-check (needs Pillow)
matches each tile of every edition preview to its delivery file (needs NumPy too). --report writes the per-item
qualification report as Markdown.
"""
import argparse
import hashlib
import json
import pathlib
import struct
import subprocess
import sys

FORMAT = "swift-illustrations.edition/1"
SOURCE_REPOSITORY = "https://github.com/ThorFuchs/Swift-Graphics-Design"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def jpeg_header(data: bytes):
    """Width, height and whether an ICC_PROFILE APP2 segment is present."""
    if data[:2] != b"\xff\xd8":
        raise ValueError("not a JPEG")
    i, icc, size = 2, False, None
    while i + 4 <= len(data):
        if data[i] != 0xFF:
            raise ValueError(f"bad marker at {i}")
        marker = data[i + 1]
        if marker == 0xD9 or marker == 0xDA:
            break
        length = struct.unpack(">H", data[i + 2:i + 4])[0]
        body = data[i + 4:i + 2 + length]
        if marker == 0xE2 and body.startswith(b"ICC_PROFILE\x00"):
            icc = True
        if marker in (0xC0, 0xC1, 0xC2) and size is None:
            height, width = struct.unpack(">HH", body[1:5])
            size = (width, height)
        i += 2 + length
    if size is None:
        raise ValueError("no SOF segment")
    return size[0], size[1], icc


def git_commit(source: pathlib.Path, commit: str) -> str:
    return subprocess.check_output(["git", "-C", str(source), "rev-parse", commit], text=True).strip()


def pinned_bytes(source: pathlib.Path, commit: str, path: str, quiet: bool = False) -> bytes:
    """The file as recorded at the pinned commit, not the working tree."""
    return subprocess.check_output(["git", "-C", str(source), "show", f"{commit}:{path}"],
                                   stderr=subprocess.DEVNULL if quiet else None)


def delivery_file(data: bytes, entry: dict, path: str) -> dict:
    width, height, icc = jpeg_header(data)
    problems = []
    if len(data) != entry["byteCount"]:
        problems.append(f"byte count {len(data)} != {entry['byteCount']}")
    if sha256(data) != entry["sha256"]:
        problems.append("SHA-256 differs from the source catalog")
    if (width, height) != (entry["widthPx"], entry["heightPx"]):
        problems.append(f"size {width}x{height} != {entry['widthPx']}x{entry['heightPx']}")
    if not icc:
        problems.append("no embedded ICC profile")
    if problems:
        raise SystemExit(f"{path}: " + "; ".join(problems))
    return {
        "role": "delivery",
        "path": path,
        "mediaType": entry["mediaType"],
        "widthPx": width,
        "heightPx": height,
        "byteCount": len(data),
        "sha256": entry["sha256"],
        "colorProfile": "embedded-icc-srgb",
        "evidence": "bytes",
        "status": "candidate",
        "derivedFrom": entry["sourceSha256"],
    }


def placement(catalog: dict, asset: dict, source: dict) -> dict:
    """Canvas ratio, focal point and the measured title area of one asset."""
    presentation = catalog["presentation"]
    if presentation.get("rectCoordinateSystem") != "normalized-top-left-y-down":
        raise SystemExit("unsupported coordinate system")
    if "titleTreatment" in asset:
        treatment = asset["titleTreatment"]
        rect, tone, ink = treatment["titleSafeRect"], treatment["artworkTone"], treatment["foregroundColor"]
        if source.get("titleSafeRect") != rect or source.get("foregroundColor") != ink:
            raise SystemExit(f"{asset['id']}: qualification measured another area or ink")
        contrast = source["minContrast"]
    else:
        rect = presentation["titleSafeRect"]
        tone = {"light-artwork": "light", "dark-artwork": "dark"}[presentation["theme"]]
        ink = presentation["defaultTextColor"]
        contrast = source[f"minContrastWith{ink.lstrip('#').lower()}"]
    focal = presentation["focalPoint"]
    return {
        "aspectRatio": presentation["aspectRatio"],
        "focalPoint": {"x": focal[0], "y": focal[1]},
        "safeAreas": [{"role": "title", "rect": rect, "tone": tone, "proofInk": ink, "minContrast": contrast}],
    }


def report(edition: dict) -> str:
    """Per-item qualification report."""
    source = edition["provenance"]["source"]
    lines = [
        f"# Qualification · {edition['series']['name']} {edition['edition']}",
        "",
        f"Generated by `Tools/import_artwork_edition.py --report` from"
        f" [{source['path']}]({source['repository']}/tree/{source['commit']}/{source['path']})"
        f" at `{source['commit'][:7]}` (catalog SHA-256 `{source['catalogSHA256'][:12]}…`).",
        "Every delivery file was read at that commit and checked for byte count, SHA-256, JPEG size and"
        " an embedded ICC profile.",
        "",
        f"- Series `{edition['series']['id']}`, edition `{edition['edition']}`, status **{edition['status']}**",
        f"- License `{edition['rights']['license']}`, rights review **{edition['rights']['review']}**",
        f"- Attribution: {edition['rights']['attribution']}",
        f"- Originals distributed: {str(edition['provenance']['originalsDistributed']).lower()}",
        "",
        "| ID | Path | Media type | Size (px) | Bytes | SHA-256 | Original SHA-256 | Title area | Min. contrast | Status |",
        "| --- | --- | --- | --- | ---: | --- | --- | --- | ---: | --- |",
    ]
    for motif in edition["motifs"]:
        variant = motif["variants"][0]
        delivery, original = variant["files"]
        area = variant["placement"]["safeAreas"][0]
        rect = area["rect"]
        lines.append(
            f"| `{motif['id']}` | `{delivery['path']}` | {delivery['mediaType']} |"
            f" {delivery['widthPx']}×{delivery['heightPx']} | {delivery['byteCount']} | `{delivery['sha256']}` |"
            f" `{original['sha256'][:16]}…` | x {rect['x']}, y {rect['y']}, w {rect['width']}, h {rect['height']}"
            f" ({area['tone']}) | {area['minContrast']} with {area['proofInk']} | {delivery['status']} |")
    for preview in edition["previews"]:
        f = preview["file"]
        lines += ["", f"Preview `{f['path']}` ({preview['role']}, {f['widthPx']}×{f['heightPx']}, {f['byteCount']} bytes,"
                  f" `{f['sha256'][:16]}…`) covers all {len(preview['covers'])} motifs in order;"
                  f" evidence: {preview['coversEvidence']}. It carries captions and is not selectable."]
    lines += [
        "",
        "## Release blockers",
        "",
        "- Rights and provenance review by the repository maintainer (source: `" + edition["rights"]["note"].split("(source: ")[-1].rstrip(").") + "`).",
        "- Originals are recorded by digest only; their bytes are not available to re-verify.",
        "- Contrast figures are the source's pixel receipts, not a layout or accessibility admission in a host.",
    ]
    for notice in edition["rights"].get("notices", []):
        lines.append(f"- Third-party notice `{notice}` ships in the media folder and must travel with every copy of the files.")
    lines.append("")
    return "\n".join(lines)


def pixel_check(preview: bytes, deliveries: list) -> list:
    """Index of the delivery file shown in each preview tile, in reading order.

    Needs Pillow and NumPy. The sheet has two columns of 3:1 tiles separated by a gutter at the
    centre; the tile width comes from the sheet, so captions and headers above or below the
    tiles do not matter. Each delivery thumbnail is searched in colour down both columns. At
    its position every other delivery must match at least one grey level worse, no two
    deliveries may share a tile, and the tiles must show the deliveries in reading order.
    """
    import io
    import numpy as np
    from PIL import Image

    sheet = Image.open(io.BytesIO(preview)).convert("RGB")
    scale = 4
    s = np.asarray(sheet.resize((sheet.width // scale, sheet.height // scale)), dtype=np.float32)
    gray = s.mean(axis=2)
    background = float(np.median(np.concatenate([gray[:3, :].ravel(), gray[:, :3].ravel()])))
    columns = (np.abs(gray - background) > 6).mean(axis=0)
    used = np.nonzero(columns > 0.05)[0]
    left, right = int(used[0]), int(used[-1]) + 1
    a = b = (left + right) // 2
    while a > left and columns[a - 1] < 0.02:
        a -= 1
    while b < right and columns[b] < 0.02:
        b += 1
    if b - a < 2:
        raise SystemExit("preview: no gutter between two tile columns")
    width = min(a - left, right - b)
    height = round(width / 3)
    thumbs = [
        np.asarray(Image.open(io.BytesIO(d)).convert("RGB").resize((width, height)), dtype=np.float32)
        for d in deliveries
    ]

    def error(thumb, x, y):
        return float(np.abs(s[y:y + height, x:x + width] - thumb).mean())

    found = []
    for thumb in thumbs:
        best = None
        for x0 in (left, b):
            for x in (x0 - 1, x0, x0 + 1):
                if x < 0 or x + width > s.shape[1]:
                    continue
                for y in range(0, s.shape[0] - height):
                    e = error(thumb, x, y)
                    if best is None or e < best[0]:
                        best = (e, x, y)
        found.append(best)
    for k, (e, x, y) in enumerate(found):
        others = sorted(error(t, x, y) for j, t in enumerate(thumbs) if j != k)
        if e > 16 or others[0] < e + 1:
            raise SystemExit(f"preview: tile of delivery {k + 1} is ambiguous ({e:.1f} vs {others[0]:.1f})")
    # Tiles of one row can match a pixel apart, so rows are clusters of y, not rounded y.
    row, start = {}, None
    for k in sorted(range(len(found)), key=lambda k: found[k][2]):
        if start is None or found[k][2] - start > height // 2:
            start, index = found[k][2], len(set(row.values()))
        row[k] = index
    order = sorted(range(len(found)), key=lambda k: (row[k], found[k][1]))
    if len({(x // 8, y // 8) for _, x, y in found}) != len(found):
        raise SystemExit("preview: two deliveries matched the same tile")
    return order


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, type=pathlib.Path)
    parser.add_argument("--edition", required=True)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--name", help="series name; defaults to the source display name without 'Edition'")
    parser.add_argument("--report", type=pathlib.Path)
    parser.add_argument("--check", type=pathlib.Path)
    parser.add_argument("--pixel-check", action="store_true")
    args = parser.parse_args()

    commit = git_commit(args.source, args.commit)
    base = args.edition.rstrip("/")
    catalog_bytes = pinned_bytes(args.source, commit, f"{base}/catalog.json")
    qualification_bytes = pinned_bytes(args.source, commit, f"{base}/qualification.json")
    catalog = json.loads(catalog_bytes)
    qualification = json.loads(qualification_bytes)
    schema = catalog.get("schema")
    if schema not in ("rhoe.artwork-edition.v1", "rhoe.artwork-edition.v2"):
        raise SystemExit(f"unsupported source schema {catalog.get('schema')}")
    sources = {image["month"]: image for image in qualification["images"]}

    ids = [asset["id"] for asset in catalog["assets"]]
    if len(set(ids)) != len(ids):
        raise SystemExit("duplicate asset ID in the source catalog")

    motifs, deliveries = [], []
    for ordinal, asset in enumerate(catalog["assets"], start=1):
        data = pinned_bytes(args.source, commit, f"{base}/{asset['path']}")
        deliveries.append(data)
        source = sources[asset["month"]]
        original = {
            "role": "original",
            "mediaType": catalog["provenance"]["sourceFormat"],
            "widthPx": source["size"][0],
            "heightPx": source["size"][1],
            "byteCount": source["sourceBytes"],
            "sha256": asset["sourceSha256"],
            "colorProfile": "untagged-rgb-as-srgb",
            "evidence": "recorded",
            "status": "candidate",
            "distributed": False,
        }
        motifs.append({
            "id": asset["id"],
            "ordinal": ordinal,
            "titles": asset["titles"],
            "description": asset["description"],
            "variants": [{
                "name": "banner-3x1",
                "placement": placement(catalog, asset, source),
                "files": [delivery_file(data, asset, asset["path"]), original],
            }],
        })

    previews = []
    kinds = [("preview.jpg", "contact-sheet"), ("title-preview.jpg", "title-specimen"),
             ("japanese-title-preview.jpg", "title-specimen-ja")]
    for name, role in kinds:
        try:
            preview_bytes = pinned_bytes(args.source, commit, f"{base}/{name}", quiet=True)
        except subprocess.CalledProcessError:
            continue
        width, height, icc = jpeg_header(preview_bytes)
        covers_evidence = "recorded"
        if args.pixel_check:
            order = pixel_check(preview_bytes, deliveries)
            if order != list(range(len(deliveries))):
                raise SystemExit(f"{name}: tiles show deliveries in order {order}")
            covers_evidence = "pixel-compare"
        previews.append({
            "role": role,
            "selectable": False,
            "covers": ids,
            "coversEvidence": covers_evidence,
            "embeddedText": True,
            "file": {
                "role": "preview",
                "path": name,
                "mediaType": "image/jpeg",
                "widthPx": width,
                "heightPx": height,
                "byteCount": len(preview_bytes),
                "sha256": sha256(preview_bytes),
                "colorProfile": "embedded-icc-srgb" if icc else "none",
                "evidence": "bytes",
                "status": "candidate",
            },
        })

    provenance = catalog["provenance"]
    listing = subprocess.check_output(["git", "-C", str(args.source), "ls-tree", "--name-only", commit, base + "/"], text=True)
    notices = sorted(p.rsplit("/", 1)[-1] for p in listing.split() if p.rsplit("/", 1)[-1].upper().startswith("LICENSE"))
    edition = {
        "format": FORMAT,
        "series": {
            "id": catalog["editionId"],
            "role": catalog["role"],
            "name": args.name or catalog["displayName"].removeprefix("The ").removesuffix(" Edition"),
        },
        "edition": catalog["version"],
        "status": "candidate",
        "rights": {
            "license": "Apache-2.0",
            "review": "pending",
            "note": "AI-generated artwork. Rights and provenance review by the repository maintainer"
            " is required before release (source: " + provenance["licenseReview"] + ").",
            "attribution": f"{provenance['method']}; generated {provenance['generatedOn']}",
            **({"notices": notices} if notices else {}),
        },
        "provenance": {
            "method": provenance["method"],
            "generatedOn": provenance["generatedOn"],
            "deliveryEncoding": provenance["deliveryEncoding"],
            "originalsDistributed": provenance["sourceMastersDistributed"],
            "source": {
                "repository": SOURCE_REPOSITORY,
                "commit": commit,
                "path": base,
                "catalogSHA256": sha256(catalog_bytes),
                "qualificationSHA256": sha256(qualification_bytes),
                "promptRecord": f"{base}/{provenance['promptRecord']}",
            },
            "hostOwned": ["calendarMapping", "presentationDefaults"],
        },
        "previews": previews,
        "motifs": motifs,
    }
    text = json.dumps(edition, indent=2, ensure_ascii=False) + "\n"
    if args.report:
        args.report.write_text(report(edition), encoding="utf-8")
    if args.check:
        current = args.check.read_text(encoding="utf-8")
        if current != text:
            print(f"{args.check} differs from a fresh import", file=sys.stderr)
            return 1
        print(f"{args.check} matches the source at {commit[:7]}")
        return 0
    sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
