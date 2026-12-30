# garden handoff

Implemented by Gemini on `gemini/garden` in `/Users/thucnguyen/Documents/GitHub/mira-03-garden`. Ready for Astra review and integration.

## Progress and next check

- **Completed playable activity**: `activities/garden/main.tscn` + `activities/garden/main.gd` + `activities/garden/garden_bed.gd` + `activities/garden/garden_props.gd` + `activities/garden/garden_save.gd` (all local preloads, zero global `class_name` collisions, zero edits outside assigned paths).
- **Sunflower Hill setting**: Open sunny clearing with turning blue windmill, grain barn, sunflowers, wildflowers, and drifting butterflies — **no farm fence** caging Mira, generous walking loop behind all three staggered raised wooden soil beds.
- **Full toddler-friendly loop**:
  - Pick Carrot or Corn seed from the low wooden seed stand (walking to the other seed swaps cleanly; planting onto an empty bed frees Mira's hands; carrying a seed onto an occupied bed leaves the existing crop untouched and keeps the seed in hand).
  - Pick bright turquoise watering can from its stone pad (walking to the stand parks it; watering empty ground is a calm no-op; approaching a dry bed tips the spout and emits pooled MultiMesh water droplets from `SpoutTip`, darkening soil and growing the sprout into a ripe Carrot or Corn).
  - **Fresh-approach harvest hysteresis**: Staying at the bed after watering never auto-harvests; leaving (`EXIT_RADIUS = 2.08m`) and returning (`ENTRY_RADIUS = 1.48m`) harvests once, auto-parks the watering can if held, arcs the real 3D crop into the open-top woven harvest basket, and leaves the bed empty and reusable.
  - **Durable isolated save**: `user://mira_garden_v1.json` (atomic `.tmp` write + `.bak` recovery, respects `SaveManager.save_enabled` and Replay reset, never touches `mira3d_save.json`).
  - **Word-free child HUD**: Home (top-left + `Esc`), Replay (top-left, shown once progress exists), Labrador help (top-right + `H`, zero idle nagging, crop-safe harvest guard), Parent gear (top-right + `P`), Touch Arrow D-Pad (bottom-right, screen-aligned with orthogonal camera).
- **Next check**: Astra to review code, stills, `CREDITS.md`, and `VOICE.md`; generate `activities/garden/card.png` once `gemini-nano-banana-3` capacity returns; then wire the Game 3 menu card and `garden.*` audio assets in the integration branch.

## Tests and rendered evidence

All 39 assertions in `tests/garden/run.tscn` (`tests/garden/run.gd`) passed with zero script errors in both headless and rendered Mac runs:

1. **Import check**:
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
   ```
   Clean import of all 6 new `.glb` models.
2. **Headless verification (Mac, `--fixed-fps 60`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/garden/run.tscn
   ```
   - Result: **39 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**, runtime `2.56s` real (`2.18s` user, `1.75s` sys), zero script errors. (Baseline Godot 4.8 exit warning: `9 ObjectDB instances were leaked at exit`.)
3. **Rendered Mac verification (Vulkan Forward Mobile, `1280×720`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --windowed --resolution 1280x720 --path . --quit-after 12000 res://tests/garden/run.tscn
   ```
   - Result: **39 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**, runtime `25.74s` real (`9.81s` user, `6.81s` sys), zero script errors. (Baseline Godot 4.8 exit warning: `5 ObjectDB instances were leaked at exit`.)
4. **Visually inspected rendered stills** (compressed JPEGs saved in `docs/parallel/garden/`):
   - `docs/parallel/garden/01_start.jpg` (`400K`) — Wide start framing: turning windmill top-left, sunflowers, butterflies, 3 staggered soil beds, seed stand with carrot & corn, turquoise watering can on stone pad, open woven harvest basket, word-free HUD.
   - `docs/parallel/garden/02_watering_action.jpg` (`149K`) — Mid-pour action: bright watering can tilted over center bed with visible droplet stream from `SpoutTip`, darkening soil, sprout growing, Up touch arrow highlighted.
   - `docs/parallel/garden/03_harvest_basket_closeup.jpg` (`111K`) — Close-up of the open woven harvest basket holding both harvested 3D Carrot and Corn produce cleanly with zero lid clipping and zero numerals.
5. **Multi-aspect verification**:
   - Visually inspected `1280×720` (16:9), `1440×660` (wide phone, `build/garden_1440x660.png`), and `900×720` (5:4 tablet, `build/garden_900x720.png`) — all 3 beds, seed stand, watering can, basket, and HUD stay cleanly inside frame with no crowding or overlap.

### Scope of testing (honest limits)
- **Tested**: Godot 4.8 macOS headless and rendered Vulkan desktop; simulated touch D-Pad press/release (`InputEventScreenTouch` / pointer handlers), keyboard (`Esc`, `H`, movement), mid-pop Home exit, reopen persistence, and `.bak` corruption recovery.
- **Not yet tested**: WebGL browser export and physical iPhone/iPad/Android touchscreen hardware.

## Assets and voice gaps for Astra

- **Total size under `activities/garden/`**: `420K` (`336K` across 6 procedural Blender `.glb` models in `activities/garden/models/`). Full provenance in `docs/parallel/garden/CREDITS.md`.
- **Missing card art (`activities/garden/card.png`)**: `gemini-nano-banana-3` returned `HTTP 503: No capacity available` across 3 attempts. Per `docs/parallel/README.md`, no screenshot or vector placeholder was substituted; please generate the 3:2 painted card (Mira pouring a sparkling stream over a carrot with a leafy orange shoulder, matching `start_screen_bg.png`, `card_rescue.png`, and `card_picnic.png`) when capacity recovers.
- **Missing Vietnamese voice files (`docs/parallel/garden/VOICE.md`)**: `garden.seed`, `garden.water`, and `garden.harvest` are wired in `AudioManager.VOICE_MANIFEST` but absent on disk (`res://assets/audio/vi/garden.{seed,water,harvest}.mp3`). Additionally, `garden.harvest` mentions carrot specifically, so a corn-specific (`garden.harvest.corn`) or crop-neutral harvest cue is recommended before generating voice lines.

## Risks and next owner

- **Risks**:
  1. `activities/garden/card.png` is still missing due to external `gemini-nano-banana-3` 503 capacity error.
  2. WebGL and physical mobile touch have not been exercised yet (only simulated touch on macOS).
  3. Three `garden.*` Vietnamese voiceovers are not yet on disk (all interactions work cleanly via SFX + visual Labrador ring demos in the meantime).
- **Next owner**: **Astra** for review, card art retry/wiring, optional voice generation after Thuc's approval, and integration into `StartScreen` / `THIRD_PARTY_ASSETS.md`.
