#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -f .godot/global_script_class_cache.cfg ]]; then
  "$engine" --headless --import
fi
log=$(mktemp)
trap 'unlink "$log"' EXIT
"$engine" --headless --fixed-fps 60 --quit-after 12000 --path . res://scenes/TestRunner.tscn "$@" 2>&1 | tee "$log"
grep -q 'SUMMARY: .* PASSED, 0 FAILED' "$log"
grep -q 'Arrow keys alone complete reunion' "$log"
if grep -Eq 'SCRIPT ERROR|Failed to load|Leaked instance|resources still in use' "$log"; then exit 1; fi
