#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Checks which media a built client carries: exactly the named products' resource bundles, and no
# image outside them. Images are recognised by content, so a renamed file is found too.
# Usage: Scripts/check-client-media.sh <client folder> [<media product> ...]
set -eu
client=$1
shift
python3 -I - "$client/.build" "$@" <<'PY'
import os, sys

build, expected = sys.argv[1], set(sys.argv[2:])
prefix = "Swift-Illustrations_"
signatures = (b"\xff\xd8\xff", b"\x89PNG\r\n\x1a\n", b"GIF8", b"%PDF-")

def is_image(path):
    with open(path, "rb") as file:
        head = file.read(4096)
    if head.startswith(signatures) or (head[:4] == b"RIFF" and head[8:12] == b"WEBP"):
        return True
    return path.lower().endswith((".svg", ".jpg", ".jpeg", ".png")) or head.lstrip().startswith((b"<svg", b"<?xml")) and b"<svg" in head

if not os.path.isdir(build):
    sys.exit(f"{build}: build the client first")
found, strays = {}, []
for folder, _, files in os.walk(build):
    parts = folder.split(os.sep)
    bundle = next((p for p in parts if p.startswith(prefix) and p.endswith((".bundle", ".resources"))), None)
    for name in files:
        path = os.path.join(folder, name)
        if os.path.islink(path) or not os.path.isfile(path):
            continue
        product = bundle[len(prefix):].rsplit(".", 1)[0] if bundle else None
        if product:
            count, size, images = found.get(product, (0, 0, 0))
            found[product] = (count + 1, size + os.path.getsize(path), images + is_image(path))
        elif is_image(path):
            strays.append(path)
for product, (count, size, images) in sorted(found.items()):
    print(f"{build}: {product}: {count} files, {images} images, {size / 1e6:.1f} MB")
problems = [f"image outside a resource bundle: {path}" for path in strays]
if "IllustrationCatalog" not in found:
    problems.append("no IllustrationCatalog resource bundle found, so nothing was checked")
with_images = {product for product, value in found.items() if value[2]}
if with_images != expected:
    problems.append(f"media products {sorted(with_images)}, expected {sorted(expected)}")
sys.exit("\n".join(problems) or 0)
PY
