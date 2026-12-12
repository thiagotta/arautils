#!/bin/bash
# Builds build/AraUtils.app.   Usage: scripts/build-app.sh [release|debug]
#
# macOS ties Accessibility and Screen Recording grants to an app's identity: its bundle id plus
# the certificate that signed it. Debug and release therefore share the same bundle id, the same
# certificate, and the same path, so one grant covers every build.
#
# An ad-hoc signature has no certificate, so its identity changes with every build and macOS asks
# again each time. This script never falls back to one silently: it stops and keeps the previous
# app. Create the certificate once with scripts/make-signing-identity.sh, or opt in to ad-hoc
# signing with ARAUTILS_SIGN_IDENTITY=- if you do not mind granting permissions again.
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-release}"
case "$configuration" in
    debug | release) ;;
    *) echo "Usage: $0 [release|debug]" >&2; exit 2 ;;
esac
identity="${ARAUTILS_SIGN_IDENTITY:-arautils-dev}"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Resources/Info.plist)"
app="build/AraUtils.app"
staged="build/.staging/AraUtils.app"

if [[ "$identity" != "-" ]] && ! security find-identity -p codesigning | grep -q "\"$identity\""; then
    echo "error: no \"$identity\" signing certificate. Run scripts/make-signing-identity.sh once." >&2
    exit 1
fi

swift build -c "$configuration" --arch arm64
products="$(swift build -c "$configuration" --arch arm64 --show-bin-path)"

rm -rf build/.staging
trap 'rm -rf build/.staging' EXIT
mkdir -p "$staged/Contents/MacOS" "$staged/Contents/Helpers" "$staged/Contents/Resources"
cp "$products/AraUtils" "$staged/Contents/MacOS/AraUtils"
cp "$products/arautils-guard" "$staged/Contents/Helpers/arautils-guard"
cp Resources/Info.plist "$staged/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/MenuBarIcon.pdf Resources/MenuBarIconOff.pdf "$staged/Contents/Resources/"

# codesign waits for a keychain dialog when it may not use the key freely; do not wait forever.
sign() {
    perl -e 'alarm shift; exec @ARGV' "${ARAUTILS_SIGN_TIMEOUT:-120}" codesign --force --sign "$identity" --identifier "$1" "$2"
}
# Inside out: the app's signature covers the helper's.
if ! sign "$bundle_id.guard" "$staged/Contents/Helpers/arautils-guard" || ! sign "$bundle_id" "$staged"; then
    echo "error: signing with \"$identity\" failed or timed out; $app was left as it was." >&2
    echo "       If macOS keeps asking for your password, run scripts/make-signing-identity.sh again." >&2
    exit 1
fi

# The requirement is what macOS stores with a grant. Check that it names the certificate, not this
# particular build.
if [[ "$identity" != "-" ]]; then
    requirement="$(codesign -d -r- "$staged" 2>/dev/null | sed -n 's/^.*designated => //p')"
    if [[ "$requirement" != "identifier \"$bundle_id\" and certificate leaf = H\""*"\"" ]]; then
        echo "error: unexpected app identity, permissions would not persist: $requirement" >&2
        exit 1
    fi
    echo "Identity: $requirement"
fi

rm -rf "$app"
mv "$staged" "$app"
echo "Built $app ($configuration)"
