# garden handoff (Round 2)

Updated by Gemini on `gemini/garden` in `/Users/thucnguyen/Documents/GitHub/mira-03-garden` in response to Astra's Round 1 review (`docs/parallel/review/REPORT.md` and `mobilegarden.jpg`). Ready for Astra re-verification and integration.

## Progress and next check

All Round 2 findings addressed strictly inside owned paths (`activities/garden/`, `tests/garden/`, `docs/parallel/garden/`):

1. **Removed destructive child replay & gated full reset behind adult confirmation**:
   - Removed `ReplayButton` completely from the child HUD (top-left now holds only Home).
   - Made `replay_garden()` strictly non-destructive (returns Mira to spawn & parks carried item without ever touching beds, basket, or save).
   - Moved full reset (`reset_garden_confirmed()`) inside Parent Controls (`ParentOverlay`) behind an inline two-step adult confirmation (`"Đặt lại vườn"` → `"Xóa toàn bộ vườn & giỏ thu hoạch?"` with `"Hủy"` and `"Xác nhận xóa"`). Closing Parent Controls resets confirmation back to hidden.
2. **Enlarged and separated both seed choices**:
   - Replaced the single narrow table with two sturdy cedar seed crates (`CarrotSeedCrate` at `(-5.35, 0, 1.15)` and `CornSeedCrate` at `(-5.35, 0, 3.45)`, separated by `2.30m`) with matte dark-earth trays (`TrayEarth`) and much larger, high-contrast 3D Carrot (`scale=3.15`) and Corn (`scale=3.70`) samples that read unmistakably at landscape phone scale (`1440×660`).
3. **Reduced Web glare at watering can and ground**:
   - Replaced the shared river-bank terrain shader on the garden clearing with a dedicated local matte meadow shader (`activities/garden/garden_ground.gdshader`, `render_mode diffuse_burley, specular_disabled`, no bright white right-side sand bank).
   - Replaced the bright stone pad under the watering can with a matte slate-earth stepping stone (`Color(0.46, 0.40, 0.32)`, `roughness=0.96`, `metallic_specular=0.05`) with a dark rim.
   - Re-exported `watering_can.glb` with matte painted enamel roughness (`0.68–0.72`, `metallic=0.0`) and slightly calmer exposure (`0.82`) and sun energy (`0.80`) for WebGL Compatibility parity.
4. **Crop-neutral harvest help**:
   - `_get_garden_help_cue()` now requests the single crop-neutral `"garden.harvest"` cue whenever **any** bed is ripe (Carrot **or** Corn), pulsing the woven harvest basket visually with zero carrot-only branching.
- **Next check**: Astra to re-verify on Mac + WebGL export, supply `activities/garden/card.png`, and wire the crop-neutral `garden.harvest` line + `garden.seed`/`garden.water` audio when approved.

## Tests and rendered evidence

All **51 assertions** in `tests/garden/run.tscn` (`tests/garden/run.gd`) passed in both headless and rendered Mac runs, including new Round 2 coverage for:
- No `ReplayButton` in child HUD; Carrot/Corn crate separation `>= 2.0m`.
- Persistence of **both ripe crops (Carrot + Corn) and harvested basket** after non-destructive `replay_garden()`, unconfirmed Parent Reset tap + Cancel, and full Home → re-entry from isolated save.
- Crop-neutral `"garden.harvest"` request when **only Corn** is ripe.
- Adult-confirmed Parent Reset (`ParentResetButton` → `ConfirmResetButton`) clearing beds, basket, and disk save cleanly.

1. **Headless verification (Mac, `--fixed-fps 60`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 15000 res://tests/garden/run.tscn
   ```
   - Result: **51 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**, runtime `10.81s` real (`8.98s` user, `6.72s` sys). (Baseline Godot 4.8 exit warning: `5 ObjectDB instances were leaked at exit`.)
2. **Rendered Mac verification (Vulkan Forward Mobile, `1280×720`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --windowed --resolution 1280x720 --path . --quit-after 15000 res://tests/garden/run.tscn
   ```
   - Result: **51 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**, runtime `47.28s` real (`27.15s` user, `14.02s` sys).
3. **Visually inspected rendered stills** (`docs/parallel/garden/`):
   - `docs/parallel/garden/01_start.jpg` (`380K`) — Confirms no child Replay button, enlarged & separated Carrot/Corn cedar crates, matte stepping-stone pad under matte turquoise can, calm matte meadow ground with zero right-side sand glare, and turning windmill backdrop.
   - `docs/parallel/garden/02_watering_action.jpg` (`141K`) — Confirms mid-pour droplet stream, soil darkening, sprout growth, matte pad when can is lifted, and no child Replay button.
   - `docs/parallel/garden/03_harvest_basket_closeup.jpg` (`104K`) — Confirms Carrots + Corn nestled cleanly inside the open woven basket with zero clipping and zero child Replay button.
   - Multi-aspect `build/garden_1440x660.png` visually inspected to verify crisp seed crate legibility and clean HUD spacing at landscape phone ratio.

### Scope of testing (honest limits)
- **Tested**: Godot 4.8 macOS headless and rendered Vulkan desktop; simulated touch D-Pad press/release, keyboard (`Esc`, `H`, `P`), accidental replay/unconfirmed reset + re-entry persistence, adult-confirmed reset, mid-pop Home exit, and `.bak` corruption recovery.
- **Not yet tested in this branch**: Re-exported WebGL browser rendering of the Round 2 matte materials/shader and physical mobile touchscreen hardware (Astra owns WebGL integration build).

## Assets and voice gaps for Astra

- **Total size under `activities/garden/`**: `440K` (`348K` across 6 Blender `.glb` models + `garden_ground.gdshader`). Full provenance in `docs/parallel/garden/CREDITS.md`.
- **Card art (`activities/garden/card.png`)**: Owned by Astra per Round 2 instructions (no art generation run in this round).
- **Voice cues (`docs/parallel/garden/VOICE.md`)**: `garden.seed`, `garden.water`, and `garden.harvest` are still unvoiced on disk; recommend updating `garden.harvest` text to a single crop-neutral line covering both carrot and corn.

## Risks and next owner

- **Risks**:
  1. WebGL brightness/glare reduction is verified in Godot Vulkan Forward Mobile and designed specifically for WebGL Compatibility (`specular_disabled`, high roughness, matte dark pad/trays), but needs Astra's WebGL re-export check to confirm final browser look.
  2. Physical phone touch ergonomics remain to be verified on device during Astra's integration gate.
- **Next owner**: **Astra** for Round 2 review, WebGL check, card art, and shared audio/Home integration.
