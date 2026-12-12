#!/bin/bash
# Renders every switcher state from fixtures to PNG for the ux-design skill's screen review.
# Needs no permissions.
set -euo pipefail
cd "$(dirname "$0")/.."

out="${1:-.build/ux-snapshots}"
swift build -c debug --arch arm64 >/dev/null
rm -rf "$out"
"$(swift build -c debug --arch arm64 --show-bin-path)/AraUtils" --snapshots "$out"
