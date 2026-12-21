#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Import one Swift-Graphics-Design artwork edition into the Swift-Illustrations format.

Reads the edition's catalog.json and qualification.json from a Swift-Graphics-Design
checkout at a pinned commit, checks every delivery file (byte count, SHA-256, JPEG
dimensions, embedded ICC profile) and writes `swift-illustrations.edition/1` JSON.

Existing IDs are kept exactly. Calendar mapping, localized titles and presentation
rules are not imported: they stay with the host and remain readable in the source
catalog, which the output pins by commit and digest.

    python3 Tools/import_artwork_edition.py --source ../Swift-Graphics-Design \
        --edition Assets/SeasonalHeaders/botanical-watercolor/v1 --commit <sha> \
        --name "Botanical Watercolor" [--check FILE] [--pixel-check]

--check compares with an existing file instead of printing. --pixel-check (needs Pillow)
matches each tile of the edition preview to its delivery file.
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


def pinned_bytes(source: pathlib.Path, commit: str, path: str) -> bytes:
    """The file as recorded at the pinned commit, not the working tree."""
    return subprocess.check_output(["git", "-C", str(source), "show", f"{commit}:{path}"])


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


def pixel_check(preview: bytes, deliveries: list) -> list:
    """Index of the best matching delivery file for each preview tile, in tile order."""
    import io
    from PIL import Image, ImageChops, ImageStat

    sheet = Image.open(io.BytesIO(preview)).convert("L")
    thumbs = [Image.open(io.BytesIO(d)).convert("L").resize((180, 60)) for d in deliveries]
    matches = []
    columns, pitch, tile = 2, 281, (714, 238)
    for k in range(len(deliveries)):
        row, column = divmod(k, columns)
        x0, y0 = (24 if column == 0 else 762), 24 + pitch * row
        best = None
        for dy in range(-8, 9, 2):
            for dx in (-4, 0, 4):
                crop = sheet.crop((x0 + dx, y0 + dy, x0 + dx + tile[0], y0 + dy + tile[1])).resize((180, 60))
                errors = [ImageStat.Stat(ImageChops.difference(crop, t)).mean[0] for t in thumbs]
                j = min(range(len(errors)), key=errors.__getitem__)
                runner_up = sorted(errors)[1]
                if best is None or errors[j] < best[1]:
                    best = (j, errors[j], runner_up)
        if not (best[1] < 4 and best[2] > 3 * best[1] + 4):
            raise SystemExit(f"preview tile {k + 1}: no unambiguous match ({best})")
        matches.append(best[0])
    return matches


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, type=pathlib.Path)
    parser.add_argument("--edition", required=True)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--name", required=True)
    parser.add_argument("--check", type=pathlib.Path)
    parser.add_argument("--pixel-check", action="store_true")
    args = parser.parse_args()

    commit = git_commit(args.source, args.commit)
    base = args.edition.rstrip("/")
    catalog_bytes = pinned_bytes(args.source, commit, f"{base}/catalog.json")
    qualification_bytes = pinned_bytes(args.source, commit, f"{base}/qualification.json")
    catalog = json.loads(catalog_bytes)
    qualification = json.loads(qualification_bytes)
    if catalog.get("schema") != "rhoe.artwork-edition.v1":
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
            "description": asset["description"],
            "variants": [{
                "name": "banner-3x1",
                "files": [delivery_file(data, asset, asset["path"]), original],
            }],
        })

    preview_bytes = pinned_bytes(args.source, commit, f"{base}/preview.jpg")
    width, height, icc = jpeg_header(preview_bytes)
    covers_evidence = "recorded"
    if args.pixel_check:
        matches = pixel_check(preview_bytes, deliveries)
        if matches != list(range(len(deliveries))):
            raise SystemExit(f"preview tiles map to {matches}")
        covers_evidence = "pixel-compare"

    provenance = catalog["provenance"]
    edition = {
        "format": FORMAT,
        "series": {"id": catalog["editionId"], "role": catalog["role"], "name": args.name},
        "edition": catalog["version"],
        "status": "candidate",
        "rights": {
            "license": "Apache-2.0",
            "review": "pending",
            "note": "AI-generated artwork. Rights and provenance review by the repository maintainer"
            " is required before release (source: " + provenance["licenseReview"] + ").",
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
            "hostOwned": ["calendarMapping", "titles", "presentation"],
        },
        "preview": {
            "role": "contact-sheet",
            "selectable": False,
            "covers": ids,
            "coversEvidence": covers_evidence,
            "embeddedText": True,
            "file": {
                "role": "preview",
                "path": "preview.jpg",
                "mediaType": "image/jpeg",
                "widthPx": width,
                "heightPx": height,
                "byteCount": len(preview_bytes),
                "sha256": sha256(preview_bytes),
                "colorProfile": "embedded-icc-srgb" if icc else "none",
                "evidence": "bytes",
                "status": "candidate",
            },
        },
        "motifs": motifs,
    }
    text = json.dumps(edition, indent=2, ensure_ascii=False) + "\n"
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
