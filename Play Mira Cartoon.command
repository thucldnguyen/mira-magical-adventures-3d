#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
exec "$engine" --path . --resolution 1280x720 -- --cartoon-motion
