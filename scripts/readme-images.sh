#!/bin/bash
# Refreshes the README's pictures in docs/images from the app icon and the snapshot gallery.
# The windows in them are fixtures, so no personal content ends up in the repository.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/ux-snapshots.sh
shots=.build/ux-snapshots
out=docs/images
mkdir -p "$out"

iconset="$(mktemp -d)/AppIcon.iconset"
trap 'rm -rf "$(dirname "$iconset")"' EXIT
iconutil -c iconset Resources/AppIcon.icns -o "$iconset"
cp "$iconset/icon_256x256.png" "$out/icon.png"

for look in light dark; do
    cp "$shots/switcher-controls-spaces-five-$look.png" "$out/switcher-$look.png"
    sips -Z 1360 "$shots/capture-dragging-$look.png" --out "$out/capture-$look.png" >/dev/null
    cp "$shots/settings-layout-$look.png" "$out/layout-$look.png"
    # The sidebar is glass, which only a window on screen has: `scripts/live-check.sh settings`.
    live=".build/live-check/live-settings-windows-$look.png"
    if [[ -f "$live" ]]; then sips -Z 1360 "$live" --out "$out/settings-$look.png" >/dev/null; else echo "Settings picture ($look) not refreshed"; fi
done
