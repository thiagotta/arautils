#!/bin/bash
# What is running, and in what condition. Read-only: starts nothing that stays, stops nothing.
cd "$(dirname "$0")/../../../.." || exit 1
app="build/AraUtils.app"
hash_of() { codesign -d -vvv "$1" 2>&1 | sed -n 's/^CDHash=//p'; }

echo "== Build under test"
echo "  commit: $(git log -1 --format='%h %s')$([[ -n "$(git status --porcelain -- Sources Package.swift Resources)" ]] && echo '  (+ uncommitted source changes)')"
built="$(hash_of "$app")"
echo "  app: ${built:-not built}"
newest="$(find Sources Resources Package.swift -type f -newer "$app/Contents/MacOS/AraUtils" 2>/dev/null | head -1)"
[[ -n "$newest" ]] && echo "  ! sources changed since this build (for example $newest)"

echo "== Running copy"
pids="$(pgrep -x AraUtils)"
[[ -z "$pids" ]] && echo "  not running"
for pid in $pids; do
    running="$(hash_of "+$pid")"
    echo "  pid $pid, started $(ps -o lstart= -p "$pid" | xargs), cpu/mem $(ps -o %cpu=,rss= -p "$pid" | xargs) KB"
    [[ -n "$built" && "$running" == "$built" ]] && echo "  is the build under test" || echo "  ! is NOT the build under test ($running)"
done

echo "== AraUtils' own permissions"
if [[ -d "$app" ]]; then scripts/diagnose.sh 2>/dev/null | sed -n '2,$p'; fi

echo "== Other window switchers running"
pgrep -lx "AltTab|Witch|Contexts|Raycast|HyperSwitch|rcmd" | sed 's/^/  ! /' || true

echo "== Crashes in the last day"
find ~/Library/Logs/DiagnosticReports -name 'AraUtils*' -mtime -1 2>/dev/null | sed 's/^/  ! /'

echo "== Log, last 10 minutes"
/usr/bin/log show --last 10m --info --debug --style compact --predicate 'subsystem == "app.arautils"' 2>/dev/null | tail -n +2 | tail -15 | cut -c1-180 | sed 's/^/  /'
