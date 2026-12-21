#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Checks delivered variant images against Production/VAR-R1 before they enter a manifest.

For every job of a jobs file it checks the file at `outputPath`:

- JPEG with an embedded sRGB ICC profile and three 8-bit channels;
- the exact aspect ratio of the variant profile (at most one pixel of rounding);
- the minimum size for `--target print` (default) or `--target screen`;
- the delivery is not the reference banner and not a full-height crop of it;
- composition hints from the pixels, reported as warnings, never as failures: whether colour
  reaches every edge (`edgeInk`), and for a 5:1 banner whether the top and bottom 10 % stay calm.

Writes a JSON report to stdout with digest, size and the measurements, and exits 1 on any
failure. The report is the input of the later manifest intake (edition 1.1.0).

    python3 Tools/check_variant_delivery.py Production/VAR-R1/jobs.json --target screen
"""

import argparse
import hashlib
import io
import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageCms

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROFILES = ROOT / "Production/VAR-R1/variants.json"


def profile(name):
    for item in json.loads(PROFILES.read_text())["profiles"]:
        if item["name"] == name:
            return item
    raise SystemExit(f"unknown variant {name}")


def edge_ink(pixels):
    """Mean distance from the paper tone in a 6 % strip along each edge, 0...1."""
    gray = pixels.mean(axis=2) / 255.0
    paper = np.percentile(gray, 99)
    ink = np.clip(paper - gray, 0, 1) + pixels.std(axis=2) / 255.0
    h, w = gray.shape
    sy, sx = max(1, h * 6 // 100), max(1, w * 6 // 100)
    return {
        "top": float(ink[:sy].mean()),
        "bottom": float(ink[-sy:].mean()),
        "left": float(ink[:, :sx].mean()),
        "right": float(ink[:, -sx:].mean()),
    }


def band_detail(pixels, top, bottom):
    """Mean local gradient in a horizontal band, a rough measure of detail."""
    gray = pixels.mean(axis=2)
    band = gray[int(top * gray.shape[0]) : int(bottom * gray.shape[0])]
    if band.shape[0] < 2:
        return 0.0
    return float(np.abs(np.diff(band, axis=0)).mean() + np.abs(np.diff(band, axis=1)).mean())


def is_crop_of(candidate, reference):
    """True when the candidate, scaled to the reference height, matches a full-height window of it."""
    ref = np.asarray(reference.convert("L"), dtype=np.int16)
    scale = ref.shape[0] / candidate.height
    width = max(1, round(candidate.width * scale))
    if width > ref.shape[1]:
        return False
    cand = np.asarray(candidate.convert("L").resize((width, ref.shape[0]), Image.Resampling.BILINEAR), dtype=np.int16)
    best = min(np.abs(ref[:, x : x + width] - cand).mean() for x in range(0, ref.shape[1] - width + 1, 2))
    # Re-encoding and rescaling leave a few levels; an unrelated picture differs by tens.
    return best < 6.0


def check(job, root, target):
    result = {"id": job["id"], "outputPath": job["outputPath"], "failures": [], "warnings": []}
    path = root / job["outputPath"]
    if not path.is_file():
        result["failures"].append("missing")
        return result
    data = path.read_bytes()
    result["sha256"] = hashlib.sha256(data).hexdigest()
    result["byteCount"] = len(data)
    image = Image.open(io.BytesIO(data))
    result["widthPx"], result["heightPx"] = image.size
    if image.format != "JPEG":
        result["failures"].append(f"format {image.format}, expected JPEG")
    if image.mode != "RGB":
        result["failures"].append(f"mode {image.mode}, expected RGB")
    icc = image.info.get("icc_profile")
    if not icc:
        result["failures"].append("no embedded ICC profile")
    else:
        description = ImageCms.getProfileDescription(ImageCms.ImageCmsProfile(io.BytesIO(icc))).strip()
        result["colorProfile"] = description
        if "sRGB" not in description:
            result["failures"].append(f"embedded ICC profile is {description!r}, not sRGB")

    spec = profile(job["variant"])
    rw, rh = spec["aspectRatio"]
    w, h = image.size
    if abs(w * rh - h * rw) > max(rw, rh):
        result["failures"].append(f"ratio {w}x{h} is not {rw}:{rh}")
    mw, mh = spec["minimumPx"][target]
    if w < mw or h < mh:
        result["failures"].append(f"{w}x{h} below the {target} minimum {mw}x{mh}")

    pixels = np.asarray(image.convert("RGB"), dtype=np.float32)
    edges = edge_ink(pixels)
    result["edgeInk"] = {k: round(v, 4) for k, v in edges.items()}
    if job["variant"] in ("portrait-2x3", "square-1x1"):
        weakest, strongest = min(edges.values()), max(edges.values())
        if strongest > 0 and weakest / strongest < 0.25:
            result["warnings"].append("one edge is nearly bare paper: check for a one-sided vignette")
    if job["variant"] == "banner-5x1":
        outer = (band_detail(pixels, 0, 0.1) + band_detail(pixels, 0.9, 1)) / 2
        inner = band_detail(pixels, 0.1, 0.9)
        result["outerBandDetail"] = round(outer / inner, 3) if inner else None
        if inner and outer / inner > 0.8:
            result["warnings"].append("top or bottom 10 % carry detail: a 7:1 crop may cut the motif")

    for reference in job.get("references", []):
        ref_path = root / reference["path"]
        if not ref_path.is_file():
            result["failures"].append(f"reference missing: {reference['path']}")
            continue
        ref_bytes = ref_path.read_bytes()
        if hashlib.sha256(ref_bytes).hexdigest() != reference["sha256"]:
            result["failures"].append(f"reference changed: {reference['path']}")
        elif ref_bytes == data:
            result["failures"].append("delivery is the reference banner")
        elif is_crop_of(image, Image.open(io.BytesIO(ref_bytes))):
            result["failures"].append("delivery is a crop of the reference banner")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("jobs", type=pathlib.Path)
    parser.add_argument("--root", type=pathlib.Path, default=ROOT)
    parser.add_argument("--target", choices=["print", "screen"], default="print")
    args = parser.parse_args()
    plan = json.loads(args.jobs.read_text())
    results = [check(job, args.root, args.target) for job in plan["jobs"]]
    failed = [r for r in results if r["failures"]]
    report = {
        "schema": "swift-illustrations.variant-delivery-check/1",
        "variant": plan["variant"],
        "target": args.target,
        "passed": len(results) - len(failed),
        "failed": len(failed),
        "results": results,
    }
    json.dump(report, sys.stdout, indent=2)
    sys.stdout.write("\n")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
