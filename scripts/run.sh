#!/bin/bash
# Builds the app, replaces any running copy, and launches it.   Usage: scripts/run.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build-app.sh "${1:-release}"
pkill -x AraUtils 2>/dev/null || true
open build/AraUtils.app
echo "AraUtils is running. Logs: log stream --level debug --predicate 'subsystem == \"app.arautils\"'"
