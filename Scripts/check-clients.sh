#!/bin/sh
# Builds and tests the client packages. The model client must not carry any image file.
# Usage: Scripts/check-clients.sh [--without-interop]
set -eu
cd "$(dirname "$0")/.."

(cd Clients/1-ModelOnly && swift test)
images=$(find Clients/1-ModelOnly/.build -name '*.jpg' -o -name '*.png' -o -name '*.svg' | wc -l | tr -d ' ')
if [ "$images" != "0" ]; then
    echo "the model client build contains $images image files" >&2
    exit 1
fi
echo "model client: no image data in the build"

(cd Clients/2-BotanicalWatercolor && swift test && swift run botanical-example 1 "${TMPDIR:-/tmp}/botanical-choice.json")

if [ "${1:-}" != "--without-interop" ]; then
    (cd Clients/3-DocumentMedia && swift test)
fi
