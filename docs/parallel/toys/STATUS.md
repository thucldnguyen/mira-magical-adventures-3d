# toys handoff

Assigned to Gemini on `gemini/toys` (`/Users/thucnguyen/Documents/GitHub/mira-04-toys`). **Round 3 complete — ready for Astra integration.**

## Progress and next check

- **Round 3 changes (`JOY.md` + playability audit)**:
  - **Removed all world mode pads & click triggers (`activities/toys/toys_activity.gd`)**: Removed all 3D walk-on variant pads and mouse/touch raycast click triggers so Mira can walk freely across the entire left meadow without ever disrupting an active search. Preserved public API `select_variant(new_variant: String)` and `variant: String` for Astra's shared selector UI. Calling `select_variant(variant)` with the current variant is a strict no-op (never resets).
  - **Per-variant state preservation (`activities/toys/toys_save.gd`, `activities/toys/toys_activity.gd`)**: Upgraded `user://mira_toys_v1.json` (backward-compatible with v1) to store independent per-variant snapshots (`variant_states["two"|"three"|"swap"]`) preserving exact `toy_index`, `target_basket_id`, `swap_pair`, `swap_dir`, `swapped` basket positions, `open_baskets`, and `in_search` / `round_state` across intentional switches and full scene reloads. Kept Watch Again (`replay_current_round()`) intact.
  - **Distinct playful toy payoffs & `joy` signal (`activities/toys/toys_activity.gd`)**:
    - Added root signal `joy(world_pos: Vector3, finale: bool)` emitted once on discovery (`finale = false`) and once at reunion finale (`finale = true`), never on load, idle, or variant restore, and cleanly cancelled if Home is pressed mid-celebration.
    - **Ball (`ball`)**: Pops out with sparkle ring + burst (`flower_bloom` + `transform_sparkle`), bounces cheerfully to Mira for a happy catch-boing (`impact_soft_medium_000` + `mushroom_chime` + cyan ring/burst), then arcs with glitter dots over to the bunny (`land_soft`), followed by bunny's supplied `Cheer` clip, rising heart, layered `reunion_fanfare` + `cheer`, and finale `joy(..., true)`.
    - **Toy Car (`toy_car`)**: Pops out with sparkles, drops onto the floor strip (`impact_wood_light_001` + `takeoff_whoosh`), drives a joyful curved victory lap past Mira leaving glitter dots (calm gentle glide in Reduced Motion), parks neatly beside the bunny (`stone_chime` + `mushroom_chime`), followed by bunny `Cheer`, rising heart, layered `reunion_fanfare` + `cheer`, and finale `joy(..., true)`.
    - Preserved Astra's neutral voice cues (`toys.observe`, `toys.find`, `toys.found`) and never plays teddy speech for ball or car.
- **Next check for Astra**:
  - Connect the shared selector UI to `select_variant(String)` / `variant` and connect the shared balloons/fireworks/rainbow overlay to the root `joy(world_pos, finale)` signal.

## Tests and rendered evidence

- **Automated headless test suite (`tests/toys/run.tscn`)**:
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/toys/run.tscn`
  - Result: **`TOYS_TESTS passed=91 failures=0`**, exit `0`, zero script errors or leaks.
  - Verified:
    - Zero world mode pads in scene; walking over all three former pad positions (`(-6.75, 0, -0.35)`, `(-6.75, 0, 2.05)`, `(-6.75, 0, 4.45)`) and clicking former pad screen coordinates during SEARCH does not switch mode or disrupt search.
    - `select_variant(same)` is a strict no-op; switching `two` → `swap` → `two` → `swap` preserves exact toy, target, swap direction, swapped basket positions, and opened empty lids both in-session and after full scene reload from isolated save.
    - Distinct playful celebrations for both `ball` and `toy_car`, emitting `joy(world_pos, false)` on discovery and `joy(world_pos, true)` on reunion finale once each; zero `joy` on load, idle, miss, or variant restore.
    - Home mid-celebration releases held touch input, stops speech, returns cleanly to `"home"`, and prevents late finale `joy` emission.
    - Independent unbiased draws (`two`, `three`, `swap`), Watch Again during swap, stationary-at-closure fresh approach, arrow & simulated touch D-Pad routes, and fixed camera.
- **Rendered GPU inspection (`1280×720`, Godot 4.8 Vulkan Forward Mobile)**:
  - Refreshed compressed stills under `docs/parallel/toys/`:
    - [01_visible_hide.jpg](01_visible_hide.jpg) — Pad-free sunlit cottage grove during visible ball hide.
    - [02_closed_search.jpg](02_closed_search.jpg) — Identical closed baskets with matte floor strip and zero glare.
    - [03_joyful_reunion.jpg](03_joyful_reunion.jpg) — Toy car reunion beside cheering bunny with expanding pink ring, rising heart, sparkles, and green New Round button.

## Assets and voice gaps for Astra

- No new assets, art, or voice files added or modified. Astra owns shared code, selector UI, lighting, cards, and voice files.

## Risks and next owner

- **Untested platforms**: Physical phone touch and WebGL export remain for Astra's combined build check.
- **Next owner**: Astra (integrate `gemini/toys` with shared selector UI and `joy` overlay).
