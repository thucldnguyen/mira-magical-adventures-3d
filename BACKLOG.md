# Shared Episode 1 backlog

## Current
Codex M10 • Testing cartoon KayKit motion on the new cast skeleton in isolation. Reserved only tools/benchmark.gd, scenes/Benchmark.tscn, motion library and performance files. Gemini owns mira.glb and mira_animator.gd. No parallel writes to those files.
Gemini Neon is already working independently on the latest cartoon Mira model and rig. Leave its files and running work alone. Codex has verified 33 checks against the previous character, including the keyboard-only reunion. Local app and captures predate the replacement. Signature and standalone launch verified before the swap. Codex owns M7 now in a private snapshot. Scope limited to performance harness, world rendering and VFX. M7a verified on isolated snapshot with 33/33 tests. See docs/PERFORMANCE.md. M7b awaits final model. Gemini keeps model, animator, imports, captures and release. Run `bash tools/handoff.sh` before editing. Never overwrite live work or assume these test results cover a later model.

## Verification checkpoint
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
- [ ] M10 • Codex testing an optional cartoon movement library with 60-bone cast skeleton. Keep model export and base animator under Gemini ownership.
- [ ] M7b P1 • Profile startup and movement with the final rig on an idle Mac. Compare three launches and a repeatable 60-second route without PNG writes. Log frame times and optimize measured bottlenecks.
- [ ] M8 P2 • Polish art and motion after the rig settles. Check face and hand poses, foreground trunk popping, tree branches and water reflections. Add a flower gift to Golden’s greeting, improve grass response and check reduced motion across all effects.
- [ ] M9 P2 • Refresh the recording and captures after integration. Verify each new voice caption against any authorized recordings before adding dialogue.
- [ ] M6 • Family playtest with Mira. Observe whether she follows the butterfly, recognizes herself and chooses to replay. Keep observations private.

## Resume
Open this folder in your editor and say “Read AGENTS.md and BACKLOG.md. Take over the active task, inspect local changes, then implement and verify the next open items. Update the baton as you go.”
