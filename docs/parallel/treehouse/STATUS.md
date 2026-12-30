# treehouse handoff

Assigned to Gemini on `gemini/treehouse`. **Ready for Astra review** (playable scene, durable persistence, automated tests, and rendered evidence complete; `activities/treehouse/card.png` pending image-generator capacity).

## Progress and next check

- **Status**: Playable implementation, automated test suite, visual verification across 3 aspect ratios, and provenance/voice documentation are complete and committed locally on `gemini/treehouse`.
- **Owned files created**:
  - `activities/treehouse/main.tscn` (Node3D root, directly launchable; auto-discovered by Home once `card.png` is added)
  - `activities/treehouse/treehouse_activity.gd` (fixed elevated camera, keyboard + touch D-pad movement, pickup/put-down/mismatch/fit hysteresis, golden hammer flourish, decoration swaps, word-free child HUD, Home/Esc cleanup, Parent Controls, quiet Labrador)
  - `activities/treehouse/treehouse_builder.gd` (stable timber stilt frame + Quaternius host tree, 4 separable parts `platform`/`ladder`/`window`/`roof` with translucent silhouettes & ground guides, 3 reusable decorations `planter`/`bunting`/`lantern`, warm window light + Golden Rabbit resident playing supplied `Idle_A`/`Cheer`/`Waving` clips)
  - `activities/treehouse/treehouse_state.gd` (versioned `user://mira_treehouse_v1.json`, atomic temp-write + `.bak` recovery, sanitization/deduplication, `SaveManager.save_enabled`/`replay` compliance, read-only `get_valley_snapshot()`)
  - `activities/treehouse/assets/` (12 unmodified CC0 Kenney GLBs + `Kenney-CC0.txt`; total raw GLBs ~140 KB, folder 224 KB with `.import` metadata)
  - `tests/treehouse/run.tscn`, `tests/treehouse/run.gd`
  - `docs/parallel/treehouse/CREDITS.md`, `VOICE.md`, `STATUS.md`, `01_empty.jpg`, `02_half_built.jpg`, `03_decorated.jpg`
- **Next check for Astra**:
  1. Generate `activities/treehouse/card.png` (3:2 painting of Mira carrying the pitched roof beside the leafy treehouse and golden hammer using `card_picnic.png`, `card_rescue.png`, `start_screen_bg.png`, and `03_decorated.jpg`) so `StartScreen` auto-discovers Treehouse on the 6-card Home screen.
  2. Replay `activities/treehouse/main.tscn` and `tests/treehouse/run.tscn` on `gemini/treehouse`, and review `VOICE.md` (`treehouse.fit`, `home.exit`) with Thuc before ElevenLabs synthesis.

## Tests and rendered evidence

### Automated headless suite
- **Import command**: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import` (0 errors on Treehouse assets/scripts)
- **Test command**: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/treehouse/run.tscn`
- **Result**: **395 passed, 0 failed** (`TREEHOUSE TESTS PASSED`, exit code `0`, ~2.2 s wall time).
- **Coverage verified**:
  - All 24 placement orders (`4!` permutations) in logic, exact 1-of-each-part enforcement, duplicate protection, wrong-socket rejection, unknown ID sanitization & deduplication, no held-item persistence.
  - Atomic `.tmp` write, `.bak` backup creation, damaged primary JSON recovery, and read-only `get_valley_snapshot()`.
  - Full physical walk via `move_up`/`move_down`/`move_left`/`move_right` in nonstandard order (`roof -> window -> platform -> ladder`), stepping away & returning to put down and re-pickup, wrong socket mismatch (piece stays with Mira), and lived-in finish (warm window light + Golden Rabbit resident).
  - Home cleanup mid-snap & mid-hammer flourish (piece already persisted before effect began, held touch released, hammer hidden, dialogue cleared), reopening after 2 pieces (2 placed retired, 2 missing on ground), returning after completion, and 2+ decoration replacements (`planter -> bunting -> lantern`) without losing treehouse structure.
  - Simulated `InputEventScreenTouch` press/release on D-Pad (`DirBtn_move_right`), Labrador `treehouse.fit` request without unsolicited speech, and zero visible child text/numerals in HUD.

### Rendered visual inspection (macOS Vulkan Forward Mobile, AMD Radeon Pro 5500M)
- **1280×720 committed stills** (compressed JPEG, ~146–151 KB each):
  - `docs/parallel/treehouse/01_empty.jpg` — Empty frame with 4 distinct sky-blue translucent silhouettes (`platform`, `ladder`, `window`, `roof`), ground approach pads + vertical guide lines, 4 wooden supply pieces on the left, 3 reusable decoration stands below, word-free HUD.
  - `docs/parallel/treehouse/02_half_built.jpg` — Platform and ladder fitted, Mira carrying scaled pitched roof with her face clearly visible, remaining window/roof silhouettes and guides clear.
  - `docs/parallel/treehouse/03_decorated.jpg` — All 4 parts fitted, warm glowing round window, flower planter on porch, Mira celebrating with golden hammer, Golden Rabbit resident cheering beside the porch.
- **Viewport framing checks** (temporary captures verified in ignored `build/`):
  - `1440×660` (`build/treehouse_1440x660.png`) and `900×720` (`build/treehouse_900x720.png`): Home, Labrador, Parent Gear, D-Pad, supply yard, decoration stands, treehouse peak, and resident rabbit all remain inside frame with zero HUD overlap or scenery obstruction.
- **Input & platform honesty**: Keyboard actions and `InputEventScreenTouch` were verified via automated Godot simulation on macOS; **physical mobile touch device and WebGL export** remain untested (Astra's integration pass).

## Assets and voice gaps for Astra

- **Missing menu card**: `activities/treehouse/card.png` could not be generated because Antigravity's built-in `gemini-nano-banana-3` returned `HTTP 503: No capacity available`. No placeholder or screenshot was substituted.
- **Missing Vietnamese audio**: `res://assets/audio/vi/treehouse.fit.mp3` and `res://assets/audio/vi/home.exit.mp3` (see `docs/parallel/treehouse/VOICE.md`). All 4 buildable parts are wooden, matching `treehouse.fit` (“Con mang miếng gỗ đến chỗ có hình giống nó nhé!”). Visual non-spoiler fallback pulses supply items (hands empty) or all remaining empty silhouettes equally (carrying).
- **Asset provenance**: Recorded with pinned commit SHA and per-file SHA-256 hashes in `docs/parallel/treehouse/CREDITS.md` (12 CC0 Kenney GLBs, ~140 KB raw).

## Risks and next owner

- **Blockers / risks**:
  1. `StartScreen` will not display the Treehouse card until `activities/treehouse/card.png` is generated and added.
  2. Physical touch phone playtest and WebGL export have not been run on this branch (desktop macOS Vulkan + headless verified only).
- **Next owner**: **Astra** (generate `activities/treehouse/card.png`, review `VOICE.md` with Thuc, replay branch, and integrate).
