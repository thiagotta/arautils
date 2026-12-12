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
    cp "$shots/settings-switcher-$look.png" "$out/settings-$look.png"
done
