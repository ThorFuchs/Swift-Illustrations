#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Checks the delivery index, then installs two editions into an empty store as a host would.
# Usage: Scripts/check-delivery.sh [<new work folder>]
set -eu
cd "$(dirname "$0")/.."
work=${1:-$(mktemp -d)/delivery}
if [ -e "$work" ]; then echo "$work exists; name a new folder" >&2; exit 1; fi
python3 Tools/build_delivery_index.py verify
python3 Tools/build_delivery_index.py review "$work/review" \
    --edition art.seasonal-header.zodiac-starlight-1.0.0 --edition solar-terms.yellow-river-1.0.0
swift run --package-path Clients/4-ResourceDelivery illustration-delivery "$work/review" "$work/store"
