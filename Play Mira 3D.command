#!/usr/bin/env bash
set -euo pipefail

# Relative-path launcher for Mira's Magical Adventures 3D
DIR="$(cd "$(dirname "$0")" && pwd)"

if [ -d "$DIR/build/Mira3D.app" ] && [ -z "$(find "$DIR/scripts" "$DIR/activities" "$DIR/assets" "$DIR/shaders" "$DIR/scenes" "$DIR/project.godot" -type f -newer "$DIR/build/Mira3D.app" -print -quit)" ]; then
  echo "Launching Mira's Magical Adventures 3D (native macOS app)..."
  open "$DIR/build/Mira3D.app"
  exit 0
fi

GODOT_BIN=""
if [ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]; then
  GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
elif command -v godot >/dev/null 2>&1; then
  GODOT_BIN="$(command -v godot)"
elif command -v godot4 >/dev/null 2>&1; then
  GODOT_BIN="$(command -v godot4)"
fi

if [ -z "$GODOT_BIN" ]; then
  echo "Error: Godot 4.8 not found in /Applications/Godot.app or PATH."
  echo "Install Godot 4.8-stable from https://godotengine.org/ and try again."
  read -r -p "Press Enter to close..."
  exit 1
fi

echo "Launching Mira's Magical Adventures 3D..."
exec "$GODOT_BIN" --path "$DIR" --maximized
