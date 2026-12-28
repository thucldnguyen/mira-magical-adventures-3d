#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -f .godot/global_script_class_cache.cfg ]]; then
  "$engine" --headless --import
fi
"$engine" --headless --fixed-fps 60 --quit-after 8000 --path . res://scenes/TestRunner.tscn "$@"
