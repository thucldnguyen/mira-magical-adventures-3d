# train handoff

Assigned to Gemini on `gemini/train`. **Playable scene, visual inspection, and automated tests are complete; ready for Astra review** (with `activities/train/card.png` pending Nano Banana image-generation capacity).

## Progress and next check

- **Implemented (`activities/train/`):**
  - `activities/train/main.tscn` & `activities/train/main.gd`: Crystal River station with open foreground platform (no tracks or barriers cutting off approaches), fixed elevated orthogonal 3D camera, screen-aligned 4-direction movement (`MiraController` with `allow_powers = false` and hidden hammer), `VFXManager`, `LabradorGuide`, word-free child HUD (Home top-left + Esc, pictorial Replay beside Home, Labrador top-right + H, Parent Gear + P, bottom-right Touch D-Pad), and clean exit/cleanup.
  - `activities/train/train_carriage.gd`: Licensed Kenney Train Kit passenger carriages (`train-locomotive-passenger-a/b.glb`, CC0 1.0) with hinged front doors, full-UV front door swatches/emblems, matching boarding mats, bright observation windows, gentle mismatch wiggle/sound (no buzzer, no blame, no hint), and one-time seat reservation.
  - `activities/train/train_passenger.gd`: Reuses the single approved `rabbit_white.glb` model family with supplied baked clips only (`Idle_A`, `Walking_A`, `Waving`, `Cheer` — zero manual bone posing), escort ring, forgiving follow distance, and bench drop-off.
  - `activities/train/train_props.gd`: Colorblind-safe procedural textures (`blue_waves` vs `gold_dots`), patterned hats, shaped suitcases (`circle` hatbox vs `triangle` prism, identical color & size), equal-color small/large door silhouettes, wooden drop-off bench, three immediately usable station mode pedestals (paired hats, shaped suitcases, two sizes), brass Train Bell, and 7-band Rainbow Arch with cloud bases.
  - `activities/train/train_save.gd`: Atomic, validated `user://mira_train_v1.json` persistence with `.tmp` rename and `.bak` recovery, respecting `SaveManager.save_enabled` and `SaveManager.replay`, and supporting injected test paths. Never touches `mira3d_save.json`.
- **Single-criterion rules verified:**
  - `color`: Blue waves vs golden dots on both hat and carriage door swatch/mat (same rabbit size, no suitcase).
  - `shape`: Circle vs triangle shaped suitcase + emblem matching door emblem (same teal-cream color, same rabbit & door size).
  - `size`: Small (`0.46`) vs large (`0.90`) rabbit matching small (`0.72×1.00`) vs large (`1.36×1.92`) door (equal coral-red color, plain door shape, no hat/suitcase).
  - Target left/right ordering varies between trips; switching rules mid-escort starts a fresh trip with zero cross-mode passengers.
- **Next check for Astra:** Replay `res://tests/train/run.tscn`, review `activities/train/main.tscn` and the 3 rendered stills, review `docs/parallel/train/VOICE.md` wording with Thuc, and generate `activities/train/card.png` once Nano Banana capacity is available so `StartScreen` automatically discovers the card.

## Tests and rendered evidence

- **Headless import:**
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import`
  - Result: Exited `0` in ~18 s; imported all 4 Kenney Train Kit GLBs and `colormap.png` with zero missing imports.
- **Automated test suite (`tests/train/run.tscn`):**
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/train/run.tscn`
  - Result: **`RAINBOW_TRAIN_TESTS passed=135 failed=0 total=135`** in **`4.23 s`** real time (exit code `0`, zero script errors).
  - Coverage: Real movement (screen-aligned `-Z`), complete 2×2 pairing matrix for `color`, `shape`, and `size` with both normal (`rev=0`) and reversed (`rev=1`) targets, wrong-then-right with the same follower, repeated door contact hysteresis, occupied-seat protection, two distinct seats, supplied `Waving`/`Cheer` clip verification, bench drop-off return, no accidental swap near another traveler, mid-escort rule switch via walking to mode pedestal, zero cross-mode passengers, Labrador silent-until-tapped + `train.shape` request, durable save + re-entry + `.bak` recovery on corrupt JSON, normal rainbow ride movement, reduced-motion stationary illuminated train, simulated touch hold (`move_right`) + release on exit, ride cancellation on exit, and fixed camera invariance.
- **Rendered visual inspection (macOS Vulkan Forward Mobile, AMD Radeon Pro 5500M):**
  - Checked `1280×720`, `1440×660` (wide), and `900×720` (small landscape) renders in Godot. Verified open foreground, feet grounded on platform, zero HUD overlap over interactive objects, legible patterns/shapes/sizes, clear seated waving rabbit in window, and bright daylight framing.
  - Visual polish applied after first render inspection: added full-UV `QuadMesh` overlays on doors/mats (fixed `BoxMesh` UV cropping on shape emblems), rebuilt Rainbow Arch as an angled 7-band curved arch with cloud bases, hid stationary boarding mats during train departure, added a clean warm-cream window interior backing behind waving rabbits, and staggered mode pedestals vertically for zero overlap.
  - Compressed stills committed under `docs/parallel/train/`:
    - [01_start_matching_cue.png](01_start_matching_cue.png) (755 KB) — Color mode start showing matching blue-waves hat ↔ blue-waves door & mat, golden-dots pair, 3 mode pedestals, bench, bell, Crystal River, and word-free HUD.
    - [02_boarded_window.png](02_boarded_window.png) (752 KB) — Blue-waves rabbit seated and waving happily behind the carriage window as the door swings open while Mira guides the golden-dots rabbit.
    - [03_rainbow_payoff.png](03_rainbow_payoff.png) (738 KB) — Both rabbits seated as the Rainbow Train rolls through the 7-band Rainbow Arch with sparkles and Replay button active.
- **Asset footprint:** `activities/train/assets/` is **456 KB** total (very light for WebGL).
- **Input & platform notes:** Movement and touch holds were verified via simulated `test_input_override` and `InputEventScreenTouch` / `_set_dir_hold` in Godot on macOS. Physical iPad/phone touch and WebGL browser export remain untested on this branch (Astra handles final Mac/Web integration testing).

## Assets and voice gaps for Astra

- **Asset provenance:** Complete SHA-256 hashes, pinned source URL, CC0 1.0 license copy, and verified animation clip list are recorded in [CREDITS.md](CREDITS.md).
- **Voice gaps:** Complete cue manifest (`train.color`, `train.shape`, `train.size`, `home.exit`) and wording audit (including the `train.shape` suitcase-vs-badge note for Thuc) are recorded in [VOICE.md](VOICE.md). No ElevenLabs calls were made.
- **Missing menu card painting (`activities/train/card.png`):** Blocked by temporary server capacity (`HTTP 503: No capacity available for model gemini-nano-banana-3`). Per `docs/parallel/README.md` rule 6, no placeholder or gameplay substitute was committed. Once capacity returns, paint a 3:2 card showing Mira guiding a blue-waves-hat rabbit to a matching rainbow carriage (using `assets/ui/card_picnic.png`, `card_rescue.png`, `start_screen_bg.png`, and `docs/parallel/train/01_start_matching_cue.png` as references) and save as `activities/train/card.png`.

## Risks and next owner

- **Risks:**
  - `StartScreen` will not auto-discover Rainbow Train until `activities/train/card.png` is added (launch `res://activities/train/main.tscn` directly in the meantime).
  - Voice cues `train.color`, `train.shape`, `train.size`, and `home.exit` await Thuc wording approval and Astra voice generation; currently Labrador provides a non-spoiling visual pulse on the active mode pedestal or Train Bell when tapped.
- **Next owner:** **Astra** (review branch `gemini/train`, paint/add `activities/train/card.png` once Nano Banana capacity returns, review `VOICE.md` with Thuc, and integrate).
