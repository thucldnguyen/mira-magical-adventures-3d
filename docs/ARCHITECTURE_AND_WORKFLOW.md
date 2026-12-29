# Architecture, Asset & Effects Workflow

## 1. Modular Architecture

The project separates responsibilities into small, composable scripts under `scripts/`:

- **Autoloads (`scripts/autoload/`)**
  - `game_state.gd`: Independent quest/rescue state machine (`LOST`, `GUARDED`, `AVAILABLE`, `FOLLOWING`, `RETURNING_HOME`, `HOME`), cleared creature flags, arrival ordering, parent settings, and reaction telemetry. Completely decoupled from animations and VFX plugins.
  - `audio_manager.gd`: Separate `Music`, `Voice`, `SFX`, and `Ambience` buses, priority Vietnamese dialogue queue with overlap prevention, hint cooldown suppression, automatic music ducking, and caption signal backup.
  - `save_manager.gd`: Atomic JSON persistence (`write tmp -> rename`), safe restoration of `FOLLOWING` and `RETURNING_HOME` states, duplicate-reunion prevention, and corrupt-file recovery.
- **Player & Powers (`scripts/player/`)**
  - `mira_controller.gd`: `CharacterBody3D` movement, single-press flight state machine (`GROUNDED`, `TAKING_OFF`, `FLYING`, `LANDING`, `SAFE_LANDING_SEARCH`), ground-projected soft shadow, water ripple detection, and shallow-crossing assisted flight.
  - `tree_assist.gd`: Measures forward progress along requested direction, handles continuous hold and repeated same-direction taps without coasting, plays rate-limited tree bump feedback, probes left/right clearance via `PhysicsShapeQueryParameters3D`, commits to one side to avoid oscillation, cancels immediately on release/reversal, and offers sparkling footprints + optional assisted flight if fully blocked.
  - `hammer_controller.gd`: Ground and midair lightning targeting (active troublemaker → reactive prop → harmless star shower), non-blocking 250ms charge choreography, live-anchored branching bolt trigger, and pause-assisted casting near closed Magic Flowers or guarded rabbits.
  - `mira_animator.gd`: Drives `Mira_Rig`'s `Skeleton3D` bones (breathing, blinking, walking, flight superhero pose, banking, hammer raise/swing, bump, celebration, and secondary spring motion on pigtails and cape) and attaches `hammer.glb` + `HammerEmitPoint` to `hand_r`.
- **World & Entities (`scripts/world/`)**
  - `rainbow_valley.gd`: Builds Rainbow Valley, lighting, Crystal River shader, Wide Wooden Bridge, `NavigationRegion3D` spanning the bridge, MultiMesh grass/wildflowers, landmarks, and reunion rainbow.
  - `rabbit_companion.gd`: Independent `NavigationAgent3D` companion AI with staggered follower slots, bridge crossing when Mira flies over water, visible glowing bubble-ride fallback if stranded, and arrival-only home counting.
  - `troublemaker.gd`: The original save keys `forest_puff`, `bubble_mischief` and `grumpy_cloud` now map to the Quaternius spider, frog and bee. Their rigs play embedded clips. Clearing an encounter restores the friendly pose and colors on subsequent loads.
  - `woodland.gd` shares four canopy materials across the interactive tree models. The shader opens a sightline around Mira and respects reduced motion.
  - `interactive_props.gd`: Reusable components for all 16+ player-triggered world reactions.
- **Camera, VFX & UI (`scripts/camera/`, `scripts/vfx/`, `scripts/ui/`)**
  - `fixed_camera.gd`: True 3D orthographic camera (`-54°` pitch, `0°` yaw/roll, fixed zoom), smooth XZ-only follow for calm ground framing during flight.
  - `occlusion_fader.gd`: Smoothly fades obstructing tree canopies and cottage/windmill roofs to keep Mira readable.
  - `vfx_manager.gd`: Reusable VFX facade (`spawn_charge`, `spawn_lightning_bolt`, `spawn_ring`, `spawn_burst`, `spawn_takeoff_swirl`, `spawn_footprints`, `spawn_rainbow`) with `reduced_motion` support.
  - `hud_controller.gd`: Three rabbit portrait cards (`?` / `❤️` / `🏠✓`), subtle offscreen cottage arrow, Vietnamese caption bar, celebration banner, and separate Parent Controls menu.

---

## 2. Renderer & Effekseer Evaluation

Godot 4.8 runs GL Compatibility and Jolt physics. See [performance measurements](PERFORMANCE.md) for earlier builds. Profile the integrated game before drawing performance conclusions.

**EffekseerForGodot4 1.80.5.1** supplies the electrical aura during charge, lightning and impact flares, takeoff vortex, airborne wind and reunion fireworks. `scripts/vfx/spell_effects.gd` loads four local resources once per valley and limits each emitter lifetime. Only Mira samples the flight ribbon. The butterfly uses the cheaper glitter dots.

The hammer arcs follow the marker’s rotation. Native Godot geometry draws the central forked beam between moving endpoints, the wake, the seven rainbow bands, the hearts and the stars. These remain available without Effekseer. Reduced motion skips extra emitters, coils, ribbon and animated finale. Reloading a finished game restores the arch silently.

Run the visual check after importing. The scene disables saves. Use an isolated copy if the main checkout is being edited.

```bash
engine=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p build
"$engine" --headless --import
"$engine" --fixed-fps 60 --resolution 1280x720 res://tests/SpellCheck.tscn
```

Review the seven PNGs in build for charge, strike, lift, flight, airbolt, family and hearts. The fixed simulation clock and screenshot writes make this unsuitable for measuring frame rate. Add `--headless` to exercise the fallback without captures.

---

## 3. Reusable Asset Workflow

- Regenerate all 26 storybook world/character GLBs with sRGB-corrected PBR materials:
  ```sh
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_world_assets.py
  ```
- Regenerate all 14 synthesized magical/nature SFX WAVs:
  ```sh
  python3 tools/build_sfx.py
  ```
- Re-import in Godot:
  ```sh
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
  ```
