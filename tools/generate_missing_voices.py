#!/usr/bin/env python3
"""Read-only dry-run voice manifest checker for Vietnamese lines.
Never makes paid API calls or generates audio automatically."""
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MANIFEST = os.path.join(os.path.dirname(__file__), "voice_manifest.json")

with open(MANIFEST, "r", encoding="utf-8") as f:
    data = json.load(f)

print(f"Locale: {data.get('locale', 'vi-VN')}")
reused = data.get("reused_verified_clips", [])
missing = data.get("missing_lines", [])

present_count = 0
missing_count = 0

if reused:
    print(f"\nReused verified clips ({len(reused)}):")
    for line in reused:
        rel_path = line["local_output_path"]
        full_path = os.path.join(ROOT, rel_path)
        exists = os.path.isfile(full_path)
        status = "PRESENT" if exists else "MISSING"
        print(f"  [{status}] {line['id']} ({line.get('speaker', 'Labrador')}) -> {rel_path}: {line['exact_vi']}")

print(f"\nTracked voice lines ({len(missing)}):")
for line in missing:
    rel_path = line["local_output_path"]
    full_path = os.path.join(ROOT, rel_path)
    exists = os.path.isfile(full_path)
    if exists:
        present_count += 1
        status = "PRESENT"
    else:
        missing_count += 1
        status = "MISSING"
    print(f"  [{status}] {line['id']} ({line.get('speaker', 'Labrador')}) -> {rel_path}: {line['exact_vi']}")

print(f"\nSummary: {present_count} present, {missing_count} missing (read-only check; no API calls made).")
sys.exit(0)
