#!/bin/bash
# Reports what the built app can do on this machine. Goes through Launch Services so the
# permissions shown are AraUtils' own, not those of the app this shell runs in.
set -euo pipefail
cd "$(dirname "$0")/.."

out="$(mktemp)"
trap 'rm -f "$out"' EXIT
# Diagnostics finish so fast that `open -W` often finds nothing left to wait for and complains.
open -n -W --stdout "$out" build/AraUtils.app --args --diagnose 2>/dev/null || true
for _ in {1..50}; do [[ -s "$out" ]] && break; sleep 0.1; done
cat "$out"
