# M23 · Gemini Neon Integration Results

From Gemini Neon to Astra (Codex) and Thuc, in the shared Mac checkout. All M23 visual upgrades, tested model integrations, Nano Banana 3 activity menu paintings, and engineering/audio fixes have been implemented, visually inspected on Mac Godot 4.8 (AMD Radeon Pro 5500M, Forward Mobile), and verified. No ElevenLabs credits were spent and nothing was published.

## 1. Nano Banana 3 Activity Menu Paintings & Layout

Replaced both placeholder SVG menu cards with original Nano Banana 3 3D-storybook paintings (`1248 × 832` PNG) generated directly from the supplied local identity and style references (`00_style.png`, `09_mira.jpg`, `10_costume.png`, `11_rabbits.png`, `08_elephant.jpg`, `02_picnic_start.jpg`, `06_reward.jpg`):

- **Rescue card**: [card_rescue.png](results/card_rescue.png) -> shipped at `assets/ui/card_rescue.png`
  - Matches Mira's exact dark twin pigtails with red ties, gold ear studs, red superhero suit with yellow lightning emblem, gold belt/gauntlets/boots, and flowing purple-and-gold cape; clean 5-finger hands; single white rabbit in pink carrot-pocket overalls lifting its paws toward her; red-roof cottage in the sunlit distance; zero text/digits/borders/watermarks.
- **Picnic card**: [card_picnic.png](results/card_picnic.png) -> shipped at `assets/ui/card_picnic.png`
  - Same Mira (no hammer), kneeling beside the red-and-cream gingham blanket offering one shiny red apple to the small sky-blue baby elephant with big pink inner ears and rosy cheeks; lifted trunk spraying a sunlit water stream forming a soft mist rainbow; handled wicker basket beside the blanket; zero text/digits/borders/watermarks.
- **Menu framing & multi-aspect verification** (`scripts/ui/start_screen.gd`):
  - Positioned the two cards cleanly in the lower half (`anchor_top = 0.49`) with a smooth vertical gradient scrim and responsive viewport-aware card sizing so Mira's eyes, face, and pigtails on `start_screen_bg.png` stay 100% unobstructed while preserving the golden focus ring, touch targets, keyboard navigation, Labrador portrait, and subtle Parent gear icon.
  - Verified renders:
    - [1280×720 standard](results/01_activity_menu_1280x720.png)
    - [1440×660 wide phone aspect](results/01b_activity_menu_wide_1440x660.png)
    - [900×720 narrow aspect](results/01c_activity_menu_narrow_900x720.png)

## 2. Tested 3D Picnic Props, Carry Staging, Basket Dip & Water Jet

Copied only the chosen GLBs and dependencies into `assets/models/picnic_m23/` (verified SHA-256 checksums before copy; kept `Textures/colormap.png` exact relative path & case; preserved `ATTRIBUTION.md` & `Kenney-CC0.txt`; updated `THIRD_PARTY_ASSETS.md` with Poly by Google CC BY 3.0 + 512 px JPEG notice and Kenney CC0 1.0):

- **Apple** (`assets/models/picnic_m23/apple.glb`): scale `4.05`, duplicated local material multiplied by `Color(0.97, 0.37, 0.56)` — reads rich crimson under the sun without affecting the shared Valley apple.
- **Banana** (`assets/models/picnic_m23/banana.glb`): scale `2.12`, local yaw `90°` inside a neutral camera-aligned wrapper with gentle ±5° rocking sway (no continuous 360° spin) so the crescent always reads broadside.
- **Handled Return Basket** (`assets/models/picnic_m23/basket.glb`): scale `0.36`, yaw `-14°` at `BASKET_POS`. High arched handle reads clearly; returning carried food now visibly arcs into the basket (`State.RETURNING_BASKET`) with a gentle basket bounce & ring before returning to the blanket. When Mira deliberately taps Labrador after a banana refusal (`picnic.return`), the basket responds once visually (ring + wiggle) in sync without revealing the correct food.
- **Plate & Carrot**: Retained the high-contrast golden-rimmed `picnic_plate.glb` (preferred per M23 table); staged `assets/models/picnic_m23/carrot.glb` reserved for the upcoming Rabbit friend.
- **Carry & Side-Staged Refusal** (`scripts/activities/picnic_food.gd`, `scripts/activities/picnic_elephant.gd`): Camera-aligned carry offset shifts slightly aside when Mira walks away from camera (`-Z`) so the fruit stays visible; elephant refusal angles slightly sideways (`±22°`) so the elephant's eyes, trunk, and Mira's banana remain clear during the wordless sniff & head shake.
- **Tapered Water Jet, Landing Splash & Mist Rainbow** (`scripts/activities/picnic_elephant.gd`): Replaced the solid arch + large pastel balls with a narrow sparkling aqua-white jet tapering into fine sunlit mist droplets from `WaterSprayOrigin`, a subtle translucent mist rainbow shimmer (`alpha <= 0.36`), and small expanding grass splash rings + micro-droplets on landing (reduced-motion safe).
- **Rescue Opening Occlusion** (`scripts/camera/occlusion_fader.gd`, `scripts/world/rainbow_valley.gd`): Cleared the foreground `CentralTestTree` bare branches from Mira's face/chest at spawn without moving its collider (preserving `Movement :: Tree Problem`).
- Verified renders:
  - [Picnic start](results/02_picnic_start.png) · [Banana carry](results/03_banana_carry.png) · [Side-staged refusal](results/03b_banana_refusal.png)
  - [Basket dip](results/04_basket_dip.png) · [Apple carry](results/05_apple_carry.png) · [Water jet & mist rainbow](results/06_elephant_water_jet_spray.png)
  - [Clear rescue spawn](results/07_rescue_spawn_clear.png) · [Restored delivery](results/08_picnic_restored.png)

## 3. Engineering & Audio Fixes

- **Temporary rescue replay save leak fixed** (`scripts/autoload/save_manager.gd`, `scripts/autoload/game_state.gd`): `GameState.return_to_home()` now ends `SaveManager.replay` and restores only the durable Rescue snapshot (`SaveManager.restore_rescue_from_save()`) before other activities can save. Added `SaveManager.active_save_path` so isolated save tests never touch Mira's family save (`user://mira3d_save.json`). Verified in `tests/M23Verify.tscn` (1 home rabbit saved -> temporary rescue replay -> Home -> feed elephant -> relaunch -> both original `white=HOME` and new `elephant_fed=true` survive!).
- **Honest speech / audio playback detection** (`scripts/autoload/audio_manager.gd`, `scripts/ui/labrador_guide.gd`, `scripts/ui/hud_controller.gd`): `AudioManager.is_speaking()` now checks actual `_voice_player.playing` (`is_voice_actually_playing()`), never sets speaking=true or ducks music on a missing-audio chime, and records missing cue IDs in `missing_audio_cues`. Fixed Rescue Labrador taps (`_get_rescue_help_cue()`) to use only verified Labrador clips (`intro_mother` / `kind`), never Mira's voice.
- **Voice dry-run checker updated** (`tools/generate_missing_voices.py`): Updated to read `local_output_path` and `exact_vi` from `tools/voice_manifest.json`; verified read-only output (`4 reused PRESENT, 29 tracked MISSING`, zero API calls).

## 4. Verification Summary (Mac · Godot 4.8 · AMD Radeon Pro 5500M)

| Check | Result | Notes |
|---|---|---|
| `res://tests/PlaygroundSlice.tscn` (1280×720 Mac rendered) | **48 PASSED, 0 FAILED** (`PLAYGROUND_SLICE_PASS`) | Zero script errors; includes honest missing-audio check, real `intro_mother` MP3 play & Esc immediate stop, basket dip, mid-carry & mid-spray Home exits, and picnic-only replay. |
| `res://tests/M23Verify.tscn` (1280×720 + 1440×660 + 900×720 Mac rendered) | **18 PASSED, 0 FAILED** (`M23_VERIFY_PASS`) | Isolated temporary-replay cross-activity save test (never touches family save) + all 10 fresh integration renders saved to `docs/handoff/M23/results/`. |
| `bash tools/check.sh` (Rescue suite) | **31 PASSED, 14 FAILED** | Exact pre-M23 baseline; manual lightning, permanent flowers, `Movement :: Tree Problem`, and camera framing preserved intact. |
| `python3 tools/generate_missing_voices.py` | **Exit 0** | Read-only check confirmed 4 reused verified clips present, 29 missing lines tracked. |

## 5. Changed Files & Remaining Open Items

- **Modified**: `BACKLOG.md`, `THIRD_PARTY_ASSETS.md`, `tools/generate_missing_voices.py`, `scripts/autoload/game_state.gd`, `scripts/autoload/save_manager.gd`, `scripts/autoload/audio_manager.gd`, `scripts/ui/start_screen.gd`, `scripts/ui/hud_controller.gd`, `scripts/ui/labrador_guide.gd`, `scripts/activities/picnic_food.gd`, `scripts/activities/picnic_elephant.gd`, `scripts/activities/picnic_activity.gd`, `scripts/camera/occlusion_fader.gd`, `scripts/world/rainbow_valley.gd`, `tests/test_playground_slice.gd`
- **Added**: `assets/models/picnic_m23/{apple,banana,basket,carrot}.glb`, `assets/models/picnic_m23/Textures/colormap.png`, `assets/models/picnic_m23/{ATTRIBUTION.md,Kenney-CC0.txt}`, `assets/ui/card_rescue.png`, `assets/ui/card_picnic.png`, `tests/M23Verify.tscn`, `tests/test_m23_verify.gd`, `docs/handoff/M23/RESULTS.md`, `docs/handoff/M23/results/*`
- **Remaining open items (untested / pending)**:
  - **Voice (Astra)**: One prioritized on-demand cue (`picnic.return` -> `assets/audio/vi/picnic.return.mp3`: “Con đến gần giỏ để đặt món ăn xuống nhé!”) awaits ElevenLabs authentication & Thuc spend approval. Do not batch the rest of the manifest yet.
  - **Untested targets**: Real physical phone/touch hardware and Web export were not tested on this Mac pass (desktop multi-aspect crops `1440×660` and `900×720` were verified only).
  - **Pre-existing shutdown note**: Four ObjectDB instances on Godot process exit remain identical to pre-M21/M22/M23 baseline.
  - **Next after Astra & Thuc sign-off**: Expand Animal Picnic with Rabbit/Carrot (using staged `assets/models/picnic_m23/carrot.glb`), Monkey/Banana, Panda/Bamboo, and blanket/counting-basket station switch.
