# treehouse handoff

Assigned to Gemini on `gemini/treehouse`. **Round 2 complete — ready for Astra review.**

## Progress and next check

- **Round 2 changes implemented**:
  1. **Distinct high-contrast landing pad silhouettes**: Replaced the four pale uniform circles with dark-timber-rimmed cream landing pads, each displaying a bold, unshaded espresso-brown silhouette of its part (`platform` planks, `ladder` rungs, `window` 4-pane frame, `roof` pitched triangle) readable at 844×390 landscape phone scale without highlighting or revealing the answer for a carried piece. Completed pads fade to soft green.
  2. **Reduced guide clutter**: Removed all overlapping bent guide rods. `ladder` (already reaching ground level) has zero extra guide meshes; elevated sockets (`platform`, `window`, `roof`) use minimal 4-bead dotted tethers along the outer edges.
  3. **Aligned post-completion Labrador cue & visual hint**: Switched completion help from `home.exit` to `treehouse.decorate` (`activities/treehouse/treehouse_activity.gd`), matching the visual pulse on available decoration stands (hands empty) or the porch decoration ring (carrying a decoration). Cancelled on decoration placement and Home/Esc.
  4. **Preserved all placement, decoration, and save behavior**: All 24 placement orders, physical walk, mismatch/put-down hysteresis, decoration swaps, mid-snap Home cleanup, and atomic `.tmp`/`.bak` save recovery remain intact.
- **Next check for Astra**:
  1. Replay `activities/treehouse/main.tscn` and `tests/treehouse/run.tscn` on `gemini/treehouse`.
  2. Supply `activities/treehouse/card.png` (Astra owns card art) and register `treehouse.decorate` in shared `AudioManager.VOICE_MANIFEST` alongside `treehouse.fit` after Thuc's wording/audio approval.

## Tests and rendered evidence

### Automated headless suite
- **Command**: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/treehouse/run.tscn`
- **Result**: **416 passed, 0 failed** (`TREEHOUSE TESTS PASSED`, exit code `0`, zero warnings/errors).
- **Round 2 assertions added** (on top of the original 395):
  - All 4 landing pads have distinct, non-empty high-contrast silhouette geometry (`_socket_emblems`).
  - `ladder` pad has 0 extra guide meshes; elevated sockets (`platform`, `window`, `roof`) use minimal beaded guides (`<= 4` meshes).
  - Post-completion Labrador help requests `treehouse.decorate` (never `home.exit`), pulses decorations + porch ring when hands are empty, and pulses porch ring (`porch_decor`) when carrying a decoration.
  - Incomplete Labrador help continues to request `treehouse.fit` with non-spoiler supply/socket visual pulse.

### Rendered visual inspection (macOS Vulkan Forward Mobile, AMD Radeon Pro 5500M)
- **Updated 1280×720 committed stills** (~152–158 KB each):
  - `docs/parallel/treehouse/01_empty.jpg` — Four dark-rimmed landing pads with distinct silhouettes (`platform`, `ladder`, `window`, `roof`), minimal outer beaded tethers (none on ladder), rose-rimmed decoration stands & porch pad, word-free HUD.
  - `docs/parallel/treehouse/02_half_built.jpg` — Platform & ladder fitted (pads faded soft green), Mira carrying scaled roof with unobstructed face, remaining `window` & `roof` pad silhouettes crisp without spoiling the answer.
  - `docs/parallel/treehouse/03_decorated.jpg` — Completed treehouse with warm glowing window, flower planter on rose-rimmed porch pad, Mira celebrating with golden hammer, Golden Rabbit resident cheering.
- **Phone-scale readability check** (temporary capture in ignored `build/treehouse_phone_844x390.png` at 844×390): All four pad silhouettes remain sharp and distinguishable at landscape phone size with zero HUD overlap.
- **Input & platform honesty**: Keyboard and `InputEventScreenTouch` verified in headless Godot on macOS; physical phone touch playtest and WebGL export remain for Astra's combined integration pass.

## Assets and voice gaps for Astra

- **Card art** (Astra-owned): `activities/treehouse/card.png` remains pending Astra's card art pass.
- **Voice cues** (Astra-owned): `treehouse.fit` and `treehouse.decorate` documented in `docs/parallel/treehouse/VOICE.md`. Note that `treehouse.decorate` needs to be added to shared `AudioManager.VOICE_MANIFEST` when Astra integrates audio.
- **Local assets**: 12 unmodified CC0 Kenney GLBs (~140 KB raw) documented with SHA-256 hashes in `docs/parallel/treehouse/CREDITS.md`.

## Risks and next owner

- **Risks**: Physical phone touch playtest and WebGL export verification are still pending Astra's combined build.
- **Next owner**: **Astra** (review Round 2 commit, add `card.png`, register `treehouse.decorate` in shared `AudioManager.VOICE_MANIFEST` with Thuc's audio approval, and integrate).
