#!/bin/bash
# Runs the unit tests. Swift Testing ships with the Command Line Tools but is not on the default
# search paths there, so point the compiler and linker at it when Xcode is not installed.
set -euo pipefail
cd "$(dirname "$0")/.."

flags=()
developer_dir="$(xcode-select -p)"
if [[ "$developer_dir" == */CommandLineTools ]]; then
    frameworks="$developer_dir/Library/Developer/Frameworks"
    flags+=(
        -Xswiftc -F"$frameworks"
        -Xswiftc -plugin-path -Xswiftc "$developer_dir/usr/lib/swift/host/plugins/testing"
        -Xlinker -F"$frameworks"
        -Xlinker -rpath -Xlinker "$frameworks"
        -Xlinker -rpath -Xlinker "$developer_dir/Library/Developer/usr/lib"
    )
fi

swift test "${flags[@]}" "$@"
