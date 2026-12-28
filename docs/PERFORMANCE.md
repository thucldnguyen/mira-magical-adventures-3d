# M7 • Render profiling, 28 December 2026

Run from the project root after import with Godot 4.8. The benchmark extends the existing demo and disables family saves. Run two quick launches and one timed launch. Keep the app visible. Do not take screenshots during the route.

```sh
for mode in quick quick route; do
  /Applications/Godot.app/Contents/MacOS/Godot --path . --resolution 1280x720 res://scenes/Benchmark.tscn -- "$mode"
done
```

The first frame is measured from engine startup. The route samples wall time between rendered frames for 60 seconds, including stalls. The game records draw calls and rendered primitives through Godot performance monitors. This measures rendering, not mission completion.

| Metric | Original | Optimized |
|---|---:|---:|
| First frame, three launches (s) | 12.52, 11.30, 16.24 | 13.93, 11.62, 10.93 |
| Average FPS | 22.5 | 36.7 |
| Median frame (ms) | 30.66 | 16.31 |
| 95th percentile (ms) | 46.85 | 30.36 |
| 99th percentile (ms) | 444.31 | 303.95 |
| Draw calls/frame | 1,278 | 486 |
| Primitives/frame | 675,887 | 174,379 |

Both copies used the same imported character (GLB SHA-1 60643f8dedd0818f8d268e7c9fd7212953aa0a8f), 1280×720 GL Compatibility, Radeon Pro 5500M. Each route recorded seven casts and one rabbit home. The demo steers by position, so paths vary slightly. This is one comparison with background work in progress, including other Godot processes. Startup and tail latency remain variable. Repeat on an idle Mac with the final animated rig.

Changes include a single 33-unit directional shadow map, skipping shadow casts on ground and small decorations, shared critter meshes, one instanced batch for trails and bursts, and skipping redundant occlusion writes. Check the far shadow boundary, grass and sparkles in future visual passes. Existing anti-aliasing and resolution remain unchanged.
