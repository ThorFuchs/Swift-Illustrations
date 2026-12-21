#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the shipped Tabler icons against a public tabler/tabler-icons checkout.

Every delivery file of `Sources/IllustrationCatalog/Catalog/tabler-icons-1.0.0.json` must be
byte-identical to `icons/<path>` in the checkout, and `LICENSE-tabler.txt` to its `LICENSE`.
The checkout must be at the commit the manifest pins. Needs no access to the curation donor.

    python3 Tools/verify_tabler_icons.py --tabler ../tabler-icons
"""
import argparse
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tabler", required=True, type=pathlib.Path)
    args = parser.parse_args()
    manifest = json.loads((ROOT / "Sources/IllustrationCatalog/Catalog/tabler-icons-1.0.0.json").read_text())
    media = ROOT / "Sources/TablerIcons/Media"
    pinned = manifest["provenance"]["source"]["commit"]
    head = subprocess.check_output(["git", "-C", str(args.tabler), "rev-parse", "HEAD"], text=True).strip()
    if head != pinned:
        print(f"checkout is at {head}, manifest pins {pinned}", file=sys.stderr)
        return 1
    problems, checked = [], set()
    for motif in manifest["motifs"]:
        for variant in motif["variants"]:
            for file in variant["files"]:
                path = file["path"]
                if path in checked:
                    continue
                checked.add(path)
                upstream = args.tabler / "icons" / path
                if not upstream.is_file() or upstream.read_bytes() != (media / path).read_bytes():
                    problems.append(path)
    if (args.tabler / "LICENSE").read_bytes() != (media / "LICENSE-tabler.txt").read_bytes():
        problems.append("LICENSE-tabler.txt")
    if problems:
        print(f"{len(problems)} files differ from Tabler at {pinned[:7]}: {problems[:10]}", file=sys.stderr)
        return 1
    print(f"{len(checked)} icon files and the license match Tabler at {pinned[:7]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
