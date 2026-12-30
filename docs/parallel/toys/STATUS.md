# toys handoff

Assigned to Gemini on `gemini/toys` (`/Users/thucnguyen/Documents/GitHub/mira-04-toys`). **Round 2 fixes complete — ready for Astra review.**

## Progress and next check

- **Round 2 fixes addressing Astra's review (`REPORT.md` & `mobiletoys.jpg`)**:
  - **Independent uniform draws (`activities/toys/toys_activity.gd`)**: Removed strict alternation (`target_basket_id == prev_target`, `rounds_played % 2`, `-swap_dir`) and 3-basket `(prev + 1) % 3` bias in `start_new_round()` and `select_variant()`. Target location, toy selection (`ball` vs `toy_car`), and swap direction (`+1` vs `-1`) are now drawn independently and uniformly via `_rng`, allowing true consecutive repeats for locations, toys, and swap directions. Added `set_rng_seed()` for deterministic testing.
  - **Exact Watch Again preserved**: `replay_current_round()` never advances `_rng` and replays the exact same `target_basket_id`, `toy_index`, `swap_pair`, and `swap_dir` without revealing the answer after closure.
  - **Phone-readable, distinct variant selectors & glare reduction (`activities/toys/toys_activity.gd`, `activities/toys/toy_basket.gd`)**:
    - Enlarged and separated the three physical variant pads (`radius 1.02`, spaced `2.4` units apart at `x = -6.75`) with distinct matte non-glare colors: deep sky-teal (`two`, 2 large baskets), warm berry-plum (`three`, 3 large baskets in triangle), and lush forest-emerald (`swap`, 2 large baskets + bold golden curved double arrows with arrowheads), plus a thick golden ring and lift on the active selector.
    - Replaced the bright cream floor strip with a matte earthy rattan-tan mat (`roughness = 0.98`, `metallic_specular = 0.0`) with dark terracotta trim, lowered sun/exposure slightly (`0.84`), and used matte non-glare lid/interior materials so WebGL (`gl_compatibility`) no longer washes out to white glare.
  - **Speech guard**: Confirmed `toys.watch` (teddy speech) is never requested for `ball` or `toy_car` across draws and Labrador help taps.
- **Next check for Astra**:
  - Replay `tests/toys/run.tscn`, verify the refreshed visuals in WebGL (`844×390`), supply `activities/toys/card.png` (Astra owns card art), and review `docs/parallel/toys/VOICE.md` with Thuc before synthesizing `toys.find.mp3`.

## Tests and rendered evidence

- **Automated headless test suite (`tests/toys/run.tscn`)**:
  - Command: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/toys/run.tscn`
  - Result: **`TOYS_TESTS passed=101 failures=0`**, exit `0`, zero script errors or leaks.
  - Round 2 deterministic assertions added:
    - Two-basket independent draws (`seed=20261230`, 24 rounds): `13/23` consecutive location repeats, `11/23` consecutive toy repeats, all `4/4` `(toy, side)` combinations observed, zero `toys.watch` requests.
    - Swap independent draws (`seed=424242`, 24 rounds): `12/23` consecutive target repeats and `11/23` consecutive `swap_dir` repeats.
    - Watch Again after independent draw preserves exact `target_basket_id`, `toy_index`, and `swap_dir`.
    - Three-basket unbiased draws (`seed=90909`, 60 rounds): even slot counts `[22, 19, 19]`, `20/59` consecutive repeats, `19/59` `(prev+1)%3` steps (unbiased).
    - Labrador help during `ball` (`toy_index=0`) and `toy_car` (`toy_index=1`) demonstrations never requests `toys.watch`.
  - Plus all 66 prior assertions (seeded targets, both swap directions with `2.90` arc separation, all misses before success, butterfly once & duplicate protection, stationary-at-closure fresh approach, mid-swap replay, closed fairness invariants, physical variant pad switching, arrow & simulated touch D-Pad routes, open-lid leave & restore, fixed camera, mid-reunion Home exit).
- **Rendered GPU inspection (Godot 4.8 Vulkan Forward Mobile, AMD Radeon Pro 5500M)**:
  - Verified `1280×720` desktop and `844×390` landscape phone framing (matching Astra's Chrome mobile viewport; temporary capture under ignored `build/toys_qa/phone_844x390.jpg` inspected and not staged).
  - Refreshed compressed stills committed under `docs/parallel/toys/`:
    - [01_visible_hide.jpg](01_visible_hide.jpg) — Start / visible hide (`1280×720`, matte rattan strip, large color-distinct variant pads, ball arcing from waving rabbit into open left basket).
    - [02_closed_search.jpg](02_closed_search.jpg) — Closed search (`1280×720`, identical closed baskets with dark wooden knobs, zero toy/shadow trace, zero glare).
    - [03_joyful_reunion.jpg](03_joyful_reunion.jpg) — Joyful recovery (`1280×720`, toy car reunited beside cheering rabbit with rising pink heart & sparkles, active 3-basket berry-plum pad highlighted, green New Round button).
- **Asset footprint & measured timings**:
  - Unchanged from Round 1: `171 KB` (`activities/toys/assets/toy_car.glb`) + `0.4 KB` (`activities/toys/assets/new_round_icon.svg`). No new assets or art generated.

## Assets and voice gaps for Astra

- Provenance in [CREDITS.md](CREDITS.md); voice manifest in [VOICE.md](VOICE.md).
- Astra owns `activities/toys/card.png`, shared code, and approved voice recordings (`toys.find.mp3`; skip teddy-specific `toys.watch` for ball/car).

## Risks and next owner

- **Untested platforms**: Physical phone touch and WebGL export remain for Astra's combined build check; desktop Vulkan `844×390` layout and simulated `InputEventScreenTouch` were verified locally.
- **Next owner**: Astra (review commit on `gemini/toys`, combine with card art and approved audio).
