#!/bin/bash
# Builds the app, replaces any running copy, and launches it.   Usage: scripts/run.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib/stop-app.sh

scripts/build-app.sh "${1:-release}"
stop_app AraUtils
open build/AraUtils.app

# Say it is running only if this build is: an old copy that survives would hide every change.
hash_of() { codesign -d -vvv "$1" 2>&1 | sed -n 's/^CDHash=//p'; }
built="$(hash_of build/AraUtils.app)"
for _ in {1..50}; do
    pid="$(pgrep -x AraUtils | head -1 || true)"
    if [[ -n "$pid" && "$(hash_of "+$pid")" == "$built" ]]; then
        echo "AraUtils is running (pid $pid, this build)."
        echo "Logs: log stream --level debug --predicate 'subsystem == \"app.arautils\"'"
        exit 0
    fi
    sleep 0.1
done
echo "error: the new build of AraUtils did not start." >&2
exit 1
