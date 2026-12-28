# Shared Episode 1 backlog

## Current
Gemini Neon owns the ongoing model, rig, base animator, screenshots, recording and release. Codex has finished M7a and the optional M10 motion mode in separate files. The regular launch still uses Gemini’s animator. Do not disturb active work. Run `bash tools/handoff.sh` before editing.

Next after Gemini finishes, run M7b on the integrated model. Compare the two launchers before changing the default. See [motion instructions](docs/CARTOON_MOTION.md) and [measurements](docs/PERFORMANCE.md). The existing standalone app may predate source changes.

## Latest checks
- The isolated cast snapshot passed 33 gameplay checks with cartoon motion and six binding/pose checks. Verified idle, walk, run, hover, horizontal flight and a midair hammer cast in renders.
- Same-model performance comparison on the preceding snapshot improved from 22.5 to 36.7 FPS. The separate 60-bone cartoon preview averaged 27.1 FPS with background work running. Long stalls remain. No release export or changes to Gemini's assets were made in this pass.

## Historical pre-swap checkpoint
- `bash tools/check.sh -- --report` passed 33/33. One arrow-key route through all three rescues, plus 24 state-level permutations. Previous audio resource shutdown errors cleared in this run.
- `bash tools/export_mac.sh` completed. Godot regenerated Effekseer framework metadata. System codesign verified the complete local bundle. The app is ignored by Git. Rebuild after a model change.
- Standalone `--smoke` rendered 90 frames at 34.1 FPS at spawn. Engine start to first frame took 18.08 s. The screenshot tour averaged 17.7 FPS with synchronous PNG writes and other processes active. Neither result represents an isolated full gameplay benchmark.
- Butterfly hints use captions, chimes and existing rabbit calls. No new recorded lines. The gameplay MP4 is historical.

## Queue
- [x] M1 P0 • Protect original save during replay, confirm deletion, keep backup, isolate tests, cancel stale speech.
- [x] M2 P0 • Bring Mother outside, reframe camera, improve color, paths, terrain, tree silhouettes, water and family reunion. Inspect actual renders.
- [x] M3 P1 • Butterfly leads toward a rabbit and back, contextual Vietnamese hints, distinct rabbit greetings and expressive Mira.
- [x] M4 P1 • Flight stars, birds, trail, magical garden, apple tree, fish, windmill, cloud and musical mushroom reactions. Respect reduced motion.
- [x] M5 P1 • Input-driven reunion, persistence and accessibility regressions, cleanup diagnostics, performance and offline macOS distribution.
- [x] M7a • Optimize render path. 60 s at 22.5 → 36.7 FPS, p95 46.85 → 30.36 ms on the same pre-swap snapshot.
- [x] M10 • Play Mira Cartoon.command uses local KayKit motion and custom cartoon hero poses on the 60-bone cast skeleton. Base animator stays independent.
- [ ] M7b P1 • Profile startup and movement with the final rig on an idle Mac. Compare three launches and a repeatable 60-second route without PNG writes. Log frame times and optimize measured bottlenecks.
- [ ] M8 P2 • Polish art and motion after the rig settles. Check face and hand poses, foreground trunk popping, tree branches and water reflections. Add a flower gift to Golden’s greeting, improve grass response and check reduced motion across all effects.
- [ ] M9 P2 • Refresh the recording and captures after integration. Verify each new voice caption against any authorized recordings before adding dialogue.
- [ ] M6 • Family playtest with Mira. Observe whether she follows the butterfly, recognizes herself and chooses to replay. Keep observations private.

## Resume
Open this folder in your editor and say “Read AGENTS.md and BACKLOG.md. Take over the active task, inspect local changes, then implement and verify the next open items. Update the baton as you go.”
