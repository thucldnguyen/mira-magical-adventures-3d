# train handoff

Assigned to Gemini on `gemini/train`. **Round 2 fixes complete, visually verified under `gl_compatibility` (including `844×390` phone landscape), and tested (`140/140` passed); ready for Astra review.**

## Round 2 Fixes Applied (Addressing Astra Release Review)

1. **Fixed Web (`gl_compatibility`) overexposed platform and lost detail:**
   - Replaced flat pale-cream platform with a procedural warm honey-wood plank texture (`Props.get_platform_texture()`, `Color(0.56, 0.43, 0.30)` planks + seams, `roughness = 0.86`) and warm golden-ochre track edge (`Color(0.76, 0.56, 0.16)`).
   - Tuned sun (`light_energy = 0.78`) and ambient (`ambient_light_energy = 0.34`) lighting plus `gl_compatibility`-safe material albedos/emissions on carriage window bays, door frames, bench drop-off mat, and Rainbow Arch clouds/bands so highlights stay crisp without clipping to pure white on WebGL.
2. **Enlarged and separated the three mode examples for phone (`844×390`) legibility & forgiving routes:**
   - Enlarged all three mode pedestals (~1.35× display scale) on contrasting dark-walnut wooden bases with slate-blue top cushions and golden active rings.
   - Separated them generously across the left/lower-left platform (`color` at `(-7.15, 0.15)`, `shape` at `(-7.15, 3.65)`, `size` at `(-4.55, 4.20)` — every pair `>= 2.6` units apart) with wide, forgiving walking lanes to the waiting passengers, bench, and carriage doors, clear of Home and Touch D-Pad.
3. **Aligned completion help to `train.bell` with bell pulse instead of `home.exit`:**
   - `_get_train_help_cue()` now returns `"train.bell"` once `is_all_boarded()` is true (replacing `"home.exit"`).
   - `_on_labrador_help_requested()` always pulses and swings the Train Bell (`bell_pulse_count`, `_bell_swing_timer`, golden ring VFX) on `"train.bell"`, matching the visual hint. Updated [VOICE.md](VOICE.md) accordingly for Astra & Thuc wording review.
4. **Expanded automated tests:**
   - Added explicit assertions for completion `train.bell` help cue + bell pulse + bell swing and generous mode pedestal separation (`>= 2.5` units), alongside the full wrong-then-right boarding matrix across all three rules (normal and reversed).

## Progress and next check

- **Owned files (`activities/train/`, `tests/train/`, `docs/parallel/train/`):**
  - `activities/train/main.tscn`, `main.gd`, `train_carriage.gd`, `train_passenger.gd`, `train_props.gd`, `train_save.gd`, and CC0 Kenney Train Kit GLBs (`456 KB` total in `activities/train/assets/`).
  - `tests/train/run.tscn` & `tests/train/run.gd` (`140` assertions).
  - `docs/parallel/train/{STATUS.md,CREDITS.md,VOICE.md}` and updated `gl_compatibility` stills `01_start_matching_cue.png`, `02_boarded_window.png`, `03_rainbow_payoff.png`.
- **Next check for Astra:** Replay `res://tests/train/run.tscn`, verify the refreshed WebGL look at `844×390`, supply `activities/train/card.png` (Astra owns all card art), and add `train.bell` (alongside `train.color`, `train.shape`, `train.size`) to shared audio/manifest after Thuc's wording sign-off.

## Tests and rendered evidence

- **Automated test suite (`tests/train/run.tscn`):**
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/train/run.tscn`
  - Result: **`RAINBOW_TRAIN_TESTS passed=140 failed=0 total=140`** (`8.24 s` real time, exit code `0`, zero script errors).
  - Verified: Real movement, full 2×2 pairing matrix for `color`, `shape`, and `size` (both normal `rev=0` and reversed `rev=1`), wrong-then-right boarding with the same follower, repeated door contact hysteresis, occupied-seat protection, two distinct seats, supplied `Waving`/`Cheer` clips, bench drop-off, no accidental swaps, mid-escort rule switch, zero cross-mode passengers, Labrador silent-until-tapped (`train.shape` mid-trip and **`train.bell` + bell pulse** on completion), generous mode pedestal separation, durable save + re-entry + `.bak` recovery, normal & reduced-motion rainbow ride, simulated touch hold release, and fixed camera invariance.
- **Rendered visual inspection (`--rendering-method gl_compatibility`, OpenGL 4.1 Compatibility matching WebGL):**
  - Inspected `844×390` (phone landscape), `1280×720`, `1440×660`, and `900×720` renders. Confirmed rich honey-wood platform planks with zero whiteout, crisp contrast on white rabbits and waving window passengers, enlarged well-separated mode pedestals clearly legible at `844×390`, and zero HUD overlap.
  - Updated compressed `gl_compatibility` stills under `docs/parallel/train/`:
    - [01_start_matching_cue.png](01_start_matching_cue.png) (979 KB) — Color mode start on textured honey-wood platform with enlarged separated mode pedestals and matching blue-waves / golden-dots cues.
    - [02_boarded_window.png](02_boarded_window.png) (978 KB) — Blue-waves rabbit waving crisply in the warm-lit carriage window while Mira guides the golden-dots rabbit.
    - [03_rainbow_payoff.png](03_rainbow_payoff.png) (970 KB) — Both rabbits seated as the Rainbow Train rolls through the 7-band Rainbow Arch with sparkles and Replay active.
- **Input & platform notes:** Verified locally on macOS (`gl_compatibility` OpenGL and headless 60 FPS). Physical phone touch and final Web browser bundle testing remain with Astra's integration gate.

## Assets and voice gaps for Astra

- **Asset provenance:** Complete SHA-256 hashes, pinned source URL, CC0 1.0 copy, and verified clips in [CREDITS.md](CREDITS.md).
- **Voice gaps:** `train.color`, `train.shape`, `train.size`, and **`train.bell`** (replacing `home.exit` on completion) are documented in [VOICE.md](VOICE.md) for Astra & Thuc review. Note: `train.bell` also needs a manifest entry in Astra-owned `scripts/autoload/audio_manager.gd` when speech is enabled.
- **Card art:** Astra owns `activities/train/card.png` (not generated on this branch).

## Risks and next owner

- **Risks:** `train.bell` currently triggers the visual bell pulse cleanly even before Astra adds `"train.bell"` to `AudioManager.VOICE_MANIFEST`; once added + recorded, Labrador will speak and pulse the bell together.
- **Next owner:** **Astra** (review `gemini/train`, verify Web build, add card art & approved voice clips, and integrate).
