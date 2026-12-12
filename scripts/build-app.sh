#!/bin/bash
# Builds build/AraUtils.app.
#
# The bundle is signed with the local "arautils-dev" identity when it exists, so the Accessibility
# and Screen Recording grants survive rebuilds (macOS ties them to the signature). Without it the
# bundle is ad-hoc signed and the grants must be given again after each build.
# Create the identity once with scripts/make-signing-identity.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-release}"
identity="${ARAUTILS_SIGN_IDENTITY:-arautils-dev}"
app="build/AraUtils.app"

swift build -c "$configuration" --arch arm64
binary="$(swift build -c "$configuration" --arch arm64 --show-bin-path)/AraUtils"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/AraUtils"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

sign() { codesign --force --sign "$1" --identifier app.arautils.AraUtils "$app" 2>&1; }

if security find-identity -p codesigning 2>/dev/null | grep -q "\"$identity\""; then
    # A locked keychain makes codesign wait for a dialog; do not hang a build on that.
    if perl -e 'alarm 30; exec @ARGV' codesign --force --sign "$identity" --identifier app.arautils.AraUtils "$app" 2>&1; then
        echo "Signed with $identity"
    else
        echo "Signing with $identity failed or timed out; falling back to ad-hoc" >&2
        sign -
    fi
else
    echo "No $identity identity; ad-hoc signing (permissions will need re-granting after each build)" >&2
    sign -
fi

echo "Built $app"
