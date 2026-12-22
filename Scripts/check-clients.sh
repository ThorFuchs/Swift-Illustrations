#!/bin/sh
# Builds and tests the client packages. The model client must not carry any image, the Botanical
# client only its own edition.
# Needs Python 3 for the media check.
# Usage: Scripts/check-clients.sh [--without-interop]
set -eu
cd "$(dirname "$0")/.."

(cd Clients/1-ModelOnly && swift test)
Scripts/check-client-media.sh Clients/1-ModelOnly

(cd Clients/2-BotanicalWatercolor && swift test && swift run botanical-example && swift run botanical-example --review 1 "${TMPDIR:-/tmp}/botanical-choice.json")
Scripts/check-client-media.sh Clients/2-BotanicalWatercolor BotanicalWatercolor

if [ "${1:-}" != "--without-interop" ]; then
    (cd Clients/3-DocumentMedia && swift test)
fi
