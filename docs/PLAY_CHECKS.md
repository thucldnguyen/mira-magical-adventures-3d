# Rescue and play checks

Run from the repository root. Use a separate copy for exports while another agent is working. The test scenes disable gameplay saves.

```bash
engine=/Applications/Godot.app/Contents/MacOS/Godot
"$engine" --headless --import
bash tools/check.sh
bash tools/check.sh -- --cartoon-motion
"$engine" --headless --fixed-fps 60 res://tests/PlayChecks.tscn
"$engine" --headless --fixed-fps 60 res://tests/PlayChecks.tscn -- --cartoon-motion
"$engine" --headless --fixed-fps 60 res://scenes/CheckCartoon.tscn -- --cartoon-motion
mkdir -p build
"$engine" --resolution 1280x720 res://tests/RescueBench.tscn
```

Expect 45 acceptance passes and 15 play passes per mode, plus six cartoon pose checks. Inspect the output for script errors. The Mac sandbox reported a system certificate lookup error at startup during headless tests.

The Jolt toys collide with scenery and cannot block the player. Navigation uses the flat play floor and static box and cylinder footprints. The valley baked 2,150 polygons on the tested snapshot. Change the source geometry and remove the flat waypoint correction before introducing sloped walkable ground. The tests follow three rabbits across the bridge and check a trunk detour, the gate, a forced missing path and bubble recovery.

## Rescue effect comparison

Godot 4.8, OpenGL Compatibility, Radeon Pro 5500M, 1280 × 720. The bench runs three two-second cycles per variant at spawn. The first cycle captures a PNG in the editor and is excluded from timing. The other two measure time between rendered frames. Check for three active plugin prints.

| Run | Native p95 | Effekseer p95 |
| --- | ---: | ---: |
| Godot project | 19.31 ms | 19.63 ms |
| Isolated signed Mac benchmark | 34.46 ms | 19.82 ms |

The isolated app used the benchmark as its main scene and included tests in its export preset. Godot regenerated the framework plist. The regular release was left alone. Short runs in fixed order with varying system load cannot establish a speed winner. The native ring stood out better against bright ground. Reduced motion uses four quiet shapes. Lightning still follows the hammer.
