# garden handoff (Round 3 · Joy & Progress)

Updated by Gemini on `gemini/garden` in `/Users/thucnguyen/Documents/GitHub/mira-03-garden` from `cd60db3` following `docs/parallel/JOY.md` and `docs/parallel/playability-audit/README.md`. Scoped strictly to `activities/garden/`, `tests/garden/`, and `docs/parallel/garden/`. Committed locally; no push or publish.

## Progress and next check

1. **Lower-center seed layout & clear spawn lane** (`activities/garden/main.gd`):
   - Moved `CarrotSeedCrate` (`(-2.65, 0, 3.65)`) and `CornSeedCrate` (`(+2.65, 0, 3.65)`) to the lower center flanking an open `5.30m` spawn lane (`MIRA_SPAWN = (0.0, 0.0, 3.65)`), each on its own rounded mulch pad so Mira walks straight up to plant and down for supplies with zero accidental swaps en route.
   - Positioned `WateringCan` lower-right at `(6.25, 0.0, 2.35)` cleanly clear of the bottom-right touch D-pad arrows (verified on `1280×720` and `1440×660`), with the 3 realistic tilled soil beds above on a rounded garden plot and the abundant open harvest basket upper-right at `(6.85, 0.0, -0.75)`.
2. **Three large outlined water droplets + clear harvest cue** (`activities/garden/garden_bed.gd`):
   - Added 3 large bold-outlined teardrop water droplets hovering cleanly above each planted bed (`WaterDropletIndicators`, zero text/numerals).
   - Each real watering pour fills the next droplet with vibrant sky-cyan + white glint and a pop animation; only the next droplet pulses during the 3-second soak cooldown and when ready; restores accurately from `water_count` on reload.
   - Keeps 3 automatic pours while standing beside a dry bed with the watering can, and at 3/3 swaps the droplets for a gentle golden floating harvest cue (`HarvestReadyCue`) + blooming colorful corner flowers while preserving fresh-approach harvest hysteresis.
3. **Joyful local world consequences, layered real SFX, and `joy` signal** (`activities/garden/main.gd`):
   - Declared `signal joy(world_pos: Vector3, finale: bool)` on the activity root `Node3D`.
   - Emits `joy(world_pos, false)` once per real planting, each of the 3 real waterings, and normal harvest; emits `joy(world_pos, true)` once at milestone harvests (every 10th produce). Never emits on load, reload restore, replay, or idle.
   - Layered real existing SFX (`footstep_snow_000`, `flower_bloom`, `bird_chirp`, `water_splash`, ascending `mushroom_chime`, `transform_sparkle`, `rabbit_hop`, `stone_chime`, `reunion_fanfare`, `cheer`), interactive meadow butterfly visits on planting and ripening, blooming corner flowers on ripe beds, abundant 24-slot harvest basket, and full `reduced_motion` support.
- **Next check**: Astra to integrate `gemini/garden` and connect the shared celebration overlay to `joy(world_pos, finale)`.

## Tests and rendered evidence

All **70 assertions** in `tests/garden/run.tscn` (`tests/garden/run.gd`) passed with zero script errors in both headless and rendered Mac runs (using isolated saves):

1. **Headless verification (Mac, `--fixed-fps 60`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 25000 res://tests/garden/run.tscn
   ```
   - Result: **70 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**.
2. **Rendered Mac verification (Vulkan Forward Mobile, `1280×720`)**:
   ```bash
   /usr/bin/time -p /Applications/Godot.app/Contents/MacOS/Godot --windowed --resolution 1280x720 --path . --quit-after 25000 res://tests/garden/run.tscn
   ```
   - Result: **70 PASSED, 0 FAILED (`GARDEN_TEST_PASS`)**, runtime `59.53s` real (baseline Godot 4.8 exit warning: `5 ObjectDB instances were leaked at exit`).
3. **New Round 3 test coverage**:
   - Open spawn lane between Carrot & Corn (`>= 4.0m` apart) and watering can clear of bottom-right touch D-pad rect.
   - 3 outlined droplets visible on plant (`0/3`, droplet 0 pulsing) → watering #1 fills 1st droplet & pulses 2nd during 3s soak cooldown → watering #2 fills 2nd & persists `water_count == 2` to disk → watering #3 ripens bed and swaps droplets for golden harvest cue.
   - Reloading a saved `2/3` bed restores 2 filled droplets & pulses 3rd droplet without emitting `joy`.
   - `joy(world_pos, finale)` emitted zero times on load/reload, once on plant, 3 times across 3 real waterings, and once with `finale = true` on 10th-harvest milestone.
4. **Visually inspected rendered stills**:
   - `docs/parallel/garden/01_start.jpg` (`400K`) — Confirms lower-center Carrot/Corn crates flanking clear spawn lane, watering can lower-right away from D-pad, 3 tilled soil beds above on rounded patch, abundant harvest basket upper-right.
   - `docs/parallel/garden/02_watering_action.jpg` (`151K`) — Confirms 3 large outlined water droplets above the center bed (1st filled cyan with glint, 2nd pulsing, 3rd outlined empty) during active watering pour.
   - `docs/parallel/garden/03_harvest_basket_closeup.jpg` (`129K`) — Confirms abundant open woven harvest basket filled with real 3D Carrot & Corn produce.
   - Also inspected `build/garden_1440x660.png` (phone ratio) confirming clean separation of can from D-pad and crisp crate legibility.

## Risks and next owner

- **Testing limits**: Verified on macOS Godot 4.8 headless and Vulkan desktop with simulated touch; WebGL Compatibility rendering of the 3D droplets and physical phone touch remain for Astra's combined integration gate.
- **Next owner**: **Astra** to merge `gemini/garden` and wire `joy(world_pos, finale)` to the shared celebration overlay.
