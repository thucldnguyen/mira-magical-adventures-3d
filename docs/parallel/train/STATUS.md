# train handoff

Assigned to Gemini on `gemini/train` (rebased onto `cd60db3`). **Round 3 (JOY.md) implementation complete, visually verified under `gl_compatibility`, and tested (`183/183` passed); ready for Astra integration.**

## Round 3 Changes Applied (`JOY.md`)

1. **Removed all walk-on world rule pads and world triggers:**
   - Removed all `ModePedestal_*` nodes, `_check_mode_pedestals()`, and world mode triggers from `activities/train/main.gd`. The wooden platform is now completely open with zero accidental rule switches while walking.
   - Preserved the public API `select_rule(new_rule: String, force_reversed: int = -1)` and `current_rule: String` for Astra's shared selector.
2. **Per-mode state preservation & safe escort resume (`train_save.gd`, `main.gd`):**
   - `user://mira_train_v1.json` now persists a `modes` dictionary (`color`, `shape`, `size`) storing separate `boarded_ids`, `reversed_targets`, `trip_index`, and `escort_id` per rule (with backward-compatible migration from flat v1 saves).
   - `select_rule(same_rule)` is a true no-op (never resets seats, escort, reversal, or ride).
   - Switching modes intentionally preserves each mode's boarded passengers, target ordering, and safely resumes its escorted passenger (with door/bench/pickup entry guards so switching while standing near a door or bench never insta-triggers).
   - Kept the starting drop-off bench and Train Bell.
3. **Magical bell ride for Mira + layered rewards + `joy` signal:**
   - Added `signal joy(world_pos: Vector3, finale: bool)` on the activity root `Node3D`.
   - Emits `joy(world_pos, false)` once per real passenger boarding (with layered existing SFX `flower_bloom` + `transform_sparkle` + `stone_chime`, Mira celebrate, and sparkle burst; never on load, idle, mismatch, or duplicate contact).
   - On Train Bell activation, **Mira's actual `MiraController` model** hops onto the locomotive's golden observation deck (`_mira_ride_anchor`), celebrates (`trigger_celebrate`) alongside both cheering/waving seated rabbits (`play_ride_cheer()`), rides through the 7-band Rainbow Arch with layered SFX (`reunion_fanfare`, `stone_chime`, `bird_chirp`, `takeoff_whoosh`, `transform_sparkle`, `flower_bloom`, `cheer`, `land_soft`), emits `joy(world_pos, true)` once at the Rainbow Arch passage, and safely reparents/restores Mira's position, shadow, and controls on completion or mid-ride exit/Home.
   - Reduced motion boards Mira onto the stationary illuminated locomotive deck with rainbow sparkles and finale `joy` without movement.

## Tests and rendered evidence

- **Automated test suite (`tests/train/run.tscn`):**
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/train/run.tscn`
  - Result: **`RAINBOW_TRAIN_TESTS passed=183 failed=0 total=183`** (`~7.4 s`, exit code `0`, zero script errors).
  - Verified: Zero walk-on mode pedestals in tree, walking over all 3 former pad positions mid-escort with zero state change, full 2×2 wrong-then-right boarding matrix across `color`/`shape`/`size` (normal + reversed), same-rule no-op, intentional mode switching & full scene reload preserving separate boarded progress, reversal, and safe escort resume per mode, `.bak` save recovery, `joy(world_pos, finale)` emitted once per real boarding and once per finale ride (zero on reload/mismatch/occupied seat), `train.bell` completion help + bell pulse, Mira's actual model boarding locomotive deck + Rainbow Arch ride + mid-ride exit/cancel restoring parent, controls, and releasing held touch, and reduced-motion stationary ride.
- **Visual verification (`--rendering-method gl_compatibility`):**
  - Verified open honey-wood platform with zero world mode pads ([01_start_matching_cue.png](01_start_matching_cue.png)), waving boarded passenger ([02_boarded_window.png](02_boarded_window.png)), and Mira's actual model smiling and riding aboard the locomotive deck through the Rainbow Arch with both rabbits waving ([03_rainbow_payoff.png](03_rainbow_payoff.png)). Fixed `mira.shadow_blob` visibility during the train ride after inspecting the still.

## Next owner

- **Astra:** Connect the shared selector UI to `select_rule(String)` / `current_rule`, connect the shared celebration overlay to `joy(world_pos: Vector3, finale: bool)`, and verify on Web/Mac integration.
