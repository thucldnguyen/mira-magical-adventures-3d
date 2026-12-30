# toys handoff

Assigned to Gemini on `gemini/toys` (`/Users/thucnguyen/Documents/GitHub/mira-04-toys`). **Ready for Astra review** (playable scene, isolated save, visual inspection, and 66/66 automated tests complete; menu card painting blocked by `gemini-nano-banana-3` HTTP 503 capacity error).

## Progress and next check

- Implemented Game 4 (**Missing Toys**) entirely inside owned paths:
  - `activities/toys/main.tscn` (`Node3D` root)
  - `activities/toys/toys_activity.gd` (sunny cottage grove, fixed orthogonal camera, Mira spawned below demonstration with `allow_powers = false` and hammer hidden, approved white rabbit using supplied `Idle_A` / `Waving` / `Cheer` clips only, show toy → arc into open basket → hide toy & shadow → close all lids together → optional slow visible swap on separated non-occluding arcs → search → joyful reunion with rising heart & sparkles)
  - `activities/toys/toy_basket.gd` (identical woven baskets reusing `assets/models/picnic_basket.glb` + shared opaque hinged lid materials, generous trigger `1.48` / exit `2.08`, fresh-approach guard)
  - `activities/toys/toy_butterfly.gd` (fluttering butterfly released once from an opened empty basket, respects reduced motion)
  - `activities/toys/toys_save.gd` (isolated versioned `user://mira_toys_v1.json` with atomic `.tmp` write, `.bak` recovery, `SaveManager.save_enabled` / `SaveManager.replay` compliance, injectable test path; never touches `mira3d_save.json`)
  - `activities/toys/toys_hud.gd` (100% word-free & numeral-free child HUD: Home top-left + `Esc`, Watch Again amber replay button, distinct emerald New Round button after reunion, Labrador top-right + `H`, Parent Gear + `P`, bottom-right touch/visual Arrow D-Pad, optional captions)
  - Physical selectable variant displays on the left grove edge (`two`, `three`, `swap`) open from the start via walking or direct tap/click, saved across sessions; unfinished rounds restore by replaying their exact demonstration.
  - Started with existing `assets/models/ball.glb` (no licensed full teddy prop available locally; no newly modeled animal created) and rotated in CC0 Quaternius `activities/toys/assets/toy_car.glb` (171 KB).
- Next check for Astra:
  1. Generate `activities/toys/card.png` (3:2 illustration of Mira peeking toward a teddy dropping into an open woven basket, using `card_picnic.png`, `card_rescue.png`, `start_screen_bg.png`, and `docs/parallel/toys/01_visible_hide.jpg`) once image generation capacity recovers, then verify Home auto-discovery on `StartScreen.tscn`.
  2. Review `docs/parallel/toys/VOICE.md` with Thuc before synthesizing `toys.find.mp3` (and optional ball/car watch cues).

## Tests and rendered evidence

- **Import check**:
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import`
  - Result: Exit `0`, zero missing imports or script errors.
- **Automated headless test suite (`tests/toys/run.tscn`)**:
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/toys/run.tscn`
  - Result: **`TOYS_TESTS passed=66 failures=0`**, exit `0`, zero errors or leaks.
  - Verified: seeded target indices (`0, 1` in two-basket; `0, 1, 2` in three-basket), both swap directions (`+1` and `-1`, max Z arc separation `2.90` units with zero occlusion), all misses before success (empty lids stay open, butterfly released once, duplicate re-entry protected), stationary beside target at closure requires fresh approach, Watch Again during swap repeats exact target/direction/toy without revealing answer, closed fairness invariants (toy hidden, toy shadows off, identical basket materials/scales/shadows), physical variant pad switching, both simulated `InputEventScreenTouch` D-Pad and arrow-key movement routes, leaving with an open lid & restoring unfinished round by replaying demonstration, fixed camera immutability, Labrador `toys.find` during search (distinct from New Round; `toys.watch` never played for non-teddy toys), and returning Home mid-reunion releasing held touch inputs and stopping speech.
- **Rendered GPU inspection (Godot 4.8 Vulkan Forward Mobile, AMD Radeon Pro 5500M)**:
  - Checked `1280×720`, `1440×660`, and `900×720` layouts (all HUD buttons, physical variant pads, baskets, rabbit, Mira's head/feet, and D-Pad clear with zero overlap or scenery occlusion).
  - Compressed stills committed under `docs/parallel/toys/`:
    - [01_visible_hide.jpg](01_visible_hide.jpg) — Start / visible hide (ball arcing from waving rabbit into open left basket, Mira below flight path, 3 physical variant displays on left).
    - [02_closed_search.jpg](02_closed_search.jpg) — Closed search (identical closed baskets with wooden lid knobs, zero toy or shadow trace).
    - [03_joyful_reunion.jpg](03_joyful_reunion.jpg) — Joyful recovery (toy car reunited beside cheering rabbit with rising pink heart & sparkles, Mira celebrating, green New Round button).
  - Temporary QA captures under ignored `build/toys_qa/` were inspected and not staged. No videos retained.
- **Asset footprint & measured timings**:
  - Added assets total: `171 KB` (`activities/toys/assets/toy_car.glb`) + `0.4 KB` (`activities/toys/assets/new_round_icon.svg`).
  - Phase timings: show toy `1.15s` (`1.45s` reduced motion), hide arc `1.25s` (`1.65s` RM), settle `0.28s`, close lids `0.48s`, slow swap `2.25s` (`3.40s` RM), reunion lift + return `~1.25s`.

## Assets and voice gaps for Astra

- Provenance recorded in [CREDITS.md](CREDITS.md).
- Voice manifest recorded in [VOICE.md](VOICE.md):
  - `toys.find.mp3` (`"Con đến gần một chiếc giỏ để mở nắp nhé!"`) — missing MP3; nonverbal fallback gently bobs all closed baskets identically.
  - `toys.watch.mp3` — intentionally gated off unless a licensed teddy prop is added.
  - `home.exit.mp3` — shared playground cue, missing MP3.
- **Menu card painting (`activities/toys/card.png`)**: Antigravity `image-generator` (`gemini-nano-banana-3`) returned `HTTP 503 UNAVAILABLE` (no server capacity). Per branch contract, no placeholder or gameplay substitute was added.

## Risks and next owner

- **Untested platforms**: Physical touch device (iOS/Android) and WebGL export were not tested on this Mac; touch input was verified via simulated `InputEventScreenTouch` events on the HUD D-Pad buttons.
- **Home discovery**: `activities/toys/main.tscn` is ready and conforms to `start_screen.gd`'s auto-discovery rule, which activates the card automatically as soon as `activities/toys/card.png` is placed.
- **Next owner**: Astra (review branch `gemini/toys`, generate/add `activities/toys/card.png`, coordinate voice synthesis with Thuc, and integrate).
