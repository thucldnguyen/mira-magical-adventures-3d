#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
mkdir -p build/templates/templates
touch build/.gdignore
template=build/templates/templates/macos.zip
if [[ ! -s "$template" ]]; then
  cp "$HOME/Library/Application Support/Godot/export_templates/4.8.stable/macos.zip" "$template"
fi
"$engine" --headless --path . --export-release macOS build/Mira3D.app
cp THIRD_PARTY_ASSETS.md build/Mira3D.app/Contents/Resources/
# Reseal the enclosing app after Godot signs the embedded framework.
codesign --force --sign - build/Mira3D.app
codesign --verify --deep --strict build/Mira3D.app
touch build/Mira3D.app
