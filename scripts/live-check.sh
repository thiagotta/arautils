#!/bin/bash
# Runs AraUtils' real window code on the throwaway windows of a small test app, with AraUtils' own
# permissions. Touches no other window. Needs Accessibility to be allowed.
# The running copy of AraUtils is left alone. `live-check.sh settings` checks AraUtils' own window
# only; it opens for a few seconds, and pictures of it are left in .build/live-check.
# `live-check.sh search` checks only the panel while searching.
# `live-check.sh drag` drags a file of the test app over the panel; it moves the pointer for a few seconds.
# `live-check.sh layout` arranges the test app's windows with the layout keys' code, and one window of its own.
# `live-check.sh capture` checks only capturing the screen, which needs Screen Recording instead.
set -euo pipefail
cd "$(dirname "$0")/.."

work=".build/live-check"
app="$work/AraTestWindows.app"
rm -rf "$work" && mkdir -p "$app/Contents/MacOS"
swiftc -swift-version 5 scripts/live-check/TestWindows.swift -o "$app/Contents/MacOS/AraTestWindows"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.arautils.TestWindows</string>
<key>CFBundleName</key><string>AraTestWindows</string>
<key>CFBundleExecutable</key><string>AraTestWindows</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
codesign --force --sign - "$app" 2>/dev/null

# The test app writes its process id, so that only this copy is ever stopped.
open -g -n "$app" --args "$PWD/$work/pid"
trap '[[ -s "$work/pid" ]] && kill "$(cat "$work/pid")" 2>/dev/null || true' EXIT
for _ in {1..50}; do [[ -s "$work/pid" ]] && break; sleep 0.1; done

# Through Launch Services, so that AraUtils' own permissions apply.
open -g -n -W --stdout "$PWD/$work/output.txt" --stderr "$PWD/$work/output.txt" build/AraUtils.app --args --live-check "$@"
guard="$(sed -n 's/^guard //p' "$work/output.txt")"
if [[ -n "$guard" ]]; then
    for _ in {1..20}; do kill -0 "$guard" 2>/dev/null || break; sleep 0.05; done
    if kill -0 "$guard" 2>/dev/null; then result="✗"; else result="✓"; fi
    echo "  $result The guard ends once AraUtils has ended" >> "$work/output.txt"
fi
grep -v "^guard " "$work/output.txt"
! grep -q "✗" "$work/output.txt"
