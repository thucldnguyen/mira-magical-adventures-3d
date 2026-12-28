#!/usr/bin/env python3
"""Dry-run voice manifest checker for optional missing Vietnamese lines.
Never makes paid API calls automatically."""
import json
import os

MANIFEST = os.path.join(os.path.dirname(__file__), "voice_manifest.json")
with open(MANIFEST, "r", encoding="utf-8") as f:
    data = json.load(f)

print(f"Locale: {data['locale']}")
for line in data["missing_lines"]:
    exists = os.path.exists(line["target_file"])
    status = "PRESENT" if exists else "MISSING (caption fallback active)"
    print(f"  [{status}] {line['id']} ({line['speaker']} / {line['cast_voice']}): {line['text']}")
