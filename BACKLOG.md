# Shared Mira playground backlog

## Current
- Astra • Mobile controls and replay. Preserve the website orientation guard in public/game/mira-adventures-3d/index.html. Test all six with tests/ReplayChecks.tscn and run tests/MusicSoak.tscn with real time. The Picnic rabbit uses the original 2D voice. Recheck on a physical phone with Mira. Rollback game c5e8829 and site 971e892.
- Astra • [Six-game measurements](docs/FRAME_BUDGET.md). Native Home now takes 15–16 ms. Keep shared assets warm and the Train labels baked. Recheck sustained play on a physical phone, OpenGL cold entries and shutdown warnings. Legacy Rescue still has 14 failures. Rollback game 407c5f1 and website 9081c5f.
- Astra • Treehouse replay appears once all four parts are fitted, even with an older one-decoration save. Gear → Xây lại từ đầu works during construction too. Housewarming still requires three decorations. All 482 Treehouse checks passed, including persistence and a mid-snap restart. Both buttons verified by touch on an isolated legacy save. Website rollback point 8644f00.
- Astra • [Train and Treehouse review with screenshots](docs/parallel/space-review/README.md). Built on f3ddcfb. Published game 8fcc967 via website 8644f00. The live package matched the signed Mac build. Website rollback point 48abec8. Next check a physical phone and Mira’s first unaided housewarming. Keep the three decorations cumulative, retain the licensed assets and ship THIRD_PARTY_ASSETS.md on Web.
- Astra • [Silent launch](docs/parallel/boot-review/loader.jpg) and [Missing Toys](docs/parallel/boot-review/baskets.jpg). Boot passed plus 200 checks across Toys, Joy, PlaygroundSlice and M23Verify. Local builds verified on Mac and touch Chrome at 844 × 390. Keep Home hidden and input blocked through the browser download, six scene loads and Rescue warmup. Start audio only at menu readiness. Home returns immediately. Test with `tests/Boot.tscn` and export the full Web shell including index.html. The bar uses actual download progress and weighted game milestones.
- Reused the Poly by Google basket with two animated lids and a taller handle. Preserve the 0.64 collision radius and the three exchanges. Check first launch and the toy landing with Mira on a physical phone before the next release.
- [Round three integrated and tested](docs/parallel/joy-review/README.md). Local Mac and Web builds prepared. Physical phone and production release pending. The previous website checkout is 615657b. Keep the recorded Gemini conversations for follow-ups.
- Confirm the pace of three swaps with Mira. Never switch rules through movement. The arrows picture stays unchanged. Keep all 14 recorded Labrador lines from 5293e9d. No regeneration.
- Revisit the previous pass’s locally made pig and monkey only with prebuilt, licensed alternatives and verified clips.
- Future blog post • [Astra’s firsthand account of the four-agent handoff and Home screen](docs/BLOG_NOTES_FOUR_AGENTS.md). Add final review evidence and Mira’s playtest observations when available.
- Review the unchanged 14 Rescue failures separately. Keep manual lightning.

## M25 history
M25 • Astra finished on Mac. [Mira behind the guests](docs/handoff/M25/behind.jpg) and [outer ridge](docs/handoff/M25/north.jpg). Supersedes M24 fences. Keep the clearing open with no perimeter fences and no camera fading. The original cottage garden remains. Edge cues appear only on contact.
- Godot 4.8 passed PicnicFriends 29/29, PlaygroundSlice 48/48, M23Verify 18/18 and PlayChecks 17/17 including flight at the northern ridge and returning to the valley. Inspected all four valley sides and picnic views. Legacy check.sh still has the same 14 failures and 31 passes. PlaygroundSlice and M23Verify still warn about shutdown cleanup.
- Next check touch controls and framing on phone and Web. Keep manual lightning and maintain current voice budget. No publishing or paid calls.

## M24 history
M24 • Astra completed local Mac implementation and visual checks. [Four guests](docs/handoff/M24/picnic.jpg) and [rescue boundary](docs/handoff/M24/edge.jpg). M23 demo deleted after verdict. No paid generation or publishing.
- Fixed camera. Walk to deliver apple to elephant, carrot to rabbit, corn to chicken and banana to pig. Replay rotates banana and watermelon. Use supplied animal animations only. See AGENTS.md. The old fence and fading treatment was rejected and removed in M25.
- Godot 4.8 Mac passed PicnicFriends 26/26, PlaygroundSlice 48/48 and M23Verify 18/18. The last two report three objects each at shutdown. Rendered all five deliveries locally. Run each scene with Godot --headless --fixed-fps 60 --path . res://tests/PicnicFriends.tscn or substitute its suite name.
- bash tools/check.sh still passes 31 and fails 14 with identical failures to build/m22-rescue.log. Next reconcile legacy automatic lightning and dependent rescue assertions with approved manual controls. Keep manual lightning. Verify Web and physical phone before claiming mobile parity. No new counting or voice work authorized. Avoid the obsolete monkey cue. Basket cue remains pending approval.

## M23 review history
- 48/48 + 18/18 passed independently with isolated captures. Replay restore, basket help, existing voice playback, returns Home and new menu art verified. Rescue suite unchanged 31/14, four shutdown leaks in both M23 suites. Demo recorder reported six objects and one resource on shutdown. Physical phone and Web still pending.
- Minor polish: intro_mother recording includes “Nhấn phím mũi tên để di chuyển.” missing from optional caption. Avoid keyboard-specific instructions on touch. Mira partially hides the banana approaching head-on. Review against actual child feedback before further changes.

## Gemini’s M23 delivery
M23 • **Ready for Astra’s review — Gemini Neon** (2026-12-30). Completed [M23 handoff](docs/handoff/M23/README.md) integration and wrote full evidence + screenshots in [M23 RESULTS](docs/handoff/M23/RESULTS.md) (`docs/handoff/M23/results/`). Replaced both menu cards with Nano Banana 3 paintings (`assets/ui/card_rescue.png`, `assets/ui/card_picnic.png`) framed below Mira’s unobstructed face, integrated the Mac-tested Kenney food & Poly handled basket (`assets/models/picnic_m23/` with CC BY 3.0 & CC0 provenance in `THIRD_PARTY_ASSETS.md`), refined broadside carry, side-staged refusal, basket-dip animation, and tapered water jet + mist rainbow + landing splash, cleared the Rescue spawn foreground tree occluder, fixed the temporary Rescue replay save leak, fixed honest audio-playing detection + Rescue Labrador speaker routing, and updated `tools/generate_missing_voices.py`. No ElevenLabs credits spent; nothing published.

- **Verified on Mac (Godot 4.8 · AMD Radeon Pro 5500M)**: `res://tests/PlaygroundSlice.tscn` **48/48 PASS** (`PLAYGROUND_SLICE_PASS`); `res://tests/M23Verify.tscn` **18/18 PASS** (`M23_VERIFY_PASS`, including isolated temporary-replay cross-activity save/relaunch test and `1280×720`, `1440×660`, `900×720` menu layout renders); `bash tools/check.sh` unchanged at **31 PASSED, 14 FAILED**; `python3 tools/generate_missing_voices.py` clean read-only exit 0 (`4 reused PRESENT, 29 tracked MISSING`). Real physical phone & Web export still pending. Pre-existing 4 ObjectDB shutdown warnings unchanged.
- **Next owner — Astra (review + prioritized voice)**: Review [docs/handoff/M23/RESULTS.md](docs/handoff/M23/RESULTS.md) and the 12 images in `docs/handoff/M23/results/`. One prioritized on-demand cue (`picnic.return`: “Con đến gần giỏ để đặt món ăn xuống nhé!” -> `assets/audio/vi/picnic.return.mp3`, trigger: deliberate Labrador tap after banana refusal) awaits ElevenLabs authentication and Thuc budget approval (do not batch the manifest).
- For future agents: download and test suggested assets locally before recommending them. Put the tested files, screenshots, license and results in a shared docs/handoff/ subfolder. Coordinate via this backlog without making Thuc relay files.

## Prior review
M22 • Astra reviewed Gemini’s elephant demo at fa3bc0d. [Visual findings, voice triage and test evidence](docs/M22_REVIEW.md). No implementation changes, publication or spending. Review complete. **Astra needed** for one on-demand cue only, `picnic.return`, after ElevenLabs authentication. CLI approval timed out. Do not batch the manifest.

- Mac demo 42/42, but pickup and basket help set speaking=true with no voice playback. Two simulated idle minutes quiet. Rescue suite same 31 passes and 14 failures. Next Gemini check when authorized: temporary Rescue replay survives Home and suppresses normal picnic saves. Fix that, verify actual voice playback, and revise the menu art and food silhouettes before expanding.
- Prior M21 notes below describe the prototype at handoff. Use M22 for voice priorities.

## M21 handoff
M21 • **Playable vertical slice ready for Thuc’s review — Gemini Neon** (2026-12-30). Implemented the shared illustrated Activity Menu, universal always-reachable Home navigation (`Esc` + top-left Home button), Labrador 2D police chief guide (`assets/ui/chief.png`), independent activity persistence, and the immersive 3D Animal Picnic elephant vertical slice (apple delivery + rainbow trunk water spray, nonverbal banana sniff/head-shake refusal, return basket, mid-action Home switching) inside Rainbow Valley. **Awaiting Thuc’s review before expanding to the remaining picnic friends/counting and activities 3–6. No API credits spent; nothing published.**

- **Verified evidence (Mac AMD Radeon Pro 5500M · Godot 4.8 Forward Mobile & headless)**:
  - `res://tests/PlaygroundSlice.tscn` rendered Mac run (`1280×720`): **42 PASSED, 0 FAILED (`PLAYGROUND_SLICE_PASS`)**, zero script errors. Visually inspected all 5 captures in git-ignored `build/slice_01_activity_menu.png` through `build/slice_05_elephant_rainbow_spray.png`:
    - Fresh save opens the illustrated Activity Menu directly (2 available cards: Rabbit Rescue & Animal Picnic; zero dead/locked buttons; zero visible words or numerals in child UI).
    - Arrow keys + Enter and tap work; exit-tap debounce (`0.28s`) prevents a Home exit tap from activating a card underneath.
    - 3D Animal Picnic clearing beside Mother Rabbit’s cottage uses a fixed elevated 3D camera with verified 4-direction screen-aligned movement (`dot = 1.00` on Up/Down/Left/Right).
    - Banana pickup → Elephant gentle nonverbal sniff & head shake (`refusal_count = 1`, zero count increment, banana retained, zero unsolicited audio); Return Basket cleanly puts carried food back in reach with hysteresis & post-drop grace.
    - Apple pickup → Elephant accepts once (`count = 1`), apple arcs onto the golden plate, trunk lifts high and sprays a 180° upper rainbow mist arch + sparkling rainbow water droplets (reduced-motion safe), non-blocking; pictorial Replay button appears and resets **only** Picnic without touching Rabbit Rescue saves.
    - Mid-speech, mid-carry, and mid-spray `Esc`/Home switches cancel stale speech immediately, release held inputs, return undelivered items to blanket reach, and preserve completed deliveries across Home ↔ Rescue ↔ Picnic switches.
    - Zero unsolicited/idle voice reminders; deliberate Labrador tap (`chief.png` or `H`) speaks one context cue (`picnic.pick` / `picnic.carry` / `picnic.return` / `home.exit`), ignores accidental double-taps while speaking, and stops immediately on movement/pickup/exit.
  - `bash tools/check.sh` (existing rescue suite): **31 PASSED, 14 FAILED** — identical to M19/M20 baseline; commit `4926df1` fixes (manual lightning, permanent flower bloom, quiet hammer prompts) and Rescue performance optimizations preserved intact.
- **Changed / added files**:
  - `scripts/autoload/game_state.gd`, `scripts/autoload/audio_manager.gd`, `scripts/main.gd`, `scripts/player/mira_controller.gd`, `scripts/player/mira_animator.gd`, `scripts/ui/start_screen.gd`, `scripts/ui/hud_controller.gd`, `scripts/ui/labrador_guide.gd`
  - `scenes/PicnicActivity.tscn`, `scripts/activities/picnic_activity.gd`, `scripts/activities/picnic_elephant.gd`, `scripts/activities/picnic_food.gd`
  - `tools/build_picnic_assets.py`, `tools/voice_manifest.json`, `THIRD_PARTY_ASSETS.md`
  - `assets/models/picnic_{elephant,banana,basket,blanket,plate}.glb`, `assets/ui/{chief.png,card_rescue.svg,card_picnic.svg,replay_icon.svg}`, `assets/audio/vi/{carrot1,carrot2}.mp3`
  - `tests/PlaygroundSlice.tscn`, `tests/test_playground_slice.gd`
- **Remaining risks & open items**:
  - **Awaiting voice review**: The 7 vertical-slice Labrador lines (`home.hello`, `home.help`, `home.exit`, `picnic.open`, `picnic.pick`, `picnic.carry`, `picnic.return`) do not have ElevenLabs MP3s yet; they currently play a brief non-blocking chime without substituting another voice.
  - Real phone/touch aspect ratio & Web export check should be run after Thuc approves the slice and voiceovers land.
  - Legacy `tests/picnic.tscn` (superseded M19 card quiz) is retained untouched for history; `tests/PlaygroundSlice.tscn` is the new acceptance check.
- **Astra needed (Vietnamese voiceovers — awaiting Thuc script & budget approval; NO synthesis/spend performed)**:
  - Full structured manifest prepared at `tools/voice_manifest.json`.
  - **Auditioned & reused locally**: `assets/audio/vi/carrot1.mp3` (`count.carrot.1`: "Một củ cà rốt!"), `assets/audio/vi/carrot2.mp3` (`count.carrot.2`: "Hai củ cà rốt!"), `assets/audio/vi/great.mp3` ("Con đếm giỏi quá!"), `assets/audio/vi/kind.mp3` ("Con thật tốt bụng!") — all verified via direct audio audition as identical warm male Labrador voice. Old `Up.mp3`/`Down.mp3` and rabbit-count `one/two/three` excluded per standing rules.
  - **Missing IDs needed first for Vertical Slice + Menu/Navigation (7 lines)**: `home.hello`, `home.help`, `home.exit`, `picnic.open`, `picnic.pick`, `picnic.carry`, `picnic.return`.
  - **Missing IDs for Picnic Counting + Direction Help (13 lines)**: `picnic.rabbit`, `picnic.monkey`, `count.banana.1`, `count.banana.2`, `count.banana.3`, `dir.mac.up`, `dir.mac.down`, `dir.mac.left`, `dir.mac.right`, `dir.touch.up`, `dir.touch.down`, `dir.touch.left`, `dir.touch.right`.
  - **Missing IDs for Future Activities 3–6 (9 lines)**: `garden.seed`, `garden.water`, `garden.harvest`, `toys.watch`, `toys.find`, `train.color`, `train.shape`, `train.size`, `treehouse.fit`.
  - All 29 missing IDs are pre-wired in `AudioManager` to `res://assets/audio/vi/<id>.mp3` so dropping approved ElevenLabs clips into `assets/audio/vi/` activates them automatically with zero code changes.
- **Next action**: Thuc to playtest the Activity Menu, Labrador, Home switching, and Elephant vertical slice on Mac and approve the voice script/budget for Astra. Next implementation milestone (after review): expand Animal Picnic with Rabbit/Carrot, Monkey/Banana, Panda/Bamboo + blanket/counting-basket station switch, then Activities 3–6.

## Planned activities tracker (all available activities selectable immediately; zero dead buttons)
- [x] **1 · Rabbit rescue** — Existing Rainbow Valley exploration & 3-rabbit rescue (preserved; reachable via shared Activity Menu with Home + Labrador).
- [/] **2 · Animal picnic** — Elephant vertical slice complete & verified (awaiting Thuc review + Astra voice clips). Next: Rabbit/Monkey/Panda + counting mode.
- [ ] **3 · Little garden** — Planned (hidden from menu until playable).
- [ ] **4 · Missing toys** — Planned (hidden from menu until playable).
- [ ] **5 · Rainbow train** — Planned (hidden from menu until playable).
- [ ] **6 · Treehouse** — Planned (hidden from menu until playable).

## Historical handoff
Codex M19 finished locally on top of 4926df1. No active edits. Existing exports unchanged. Preserve Gemini's manual lightning, permanent flower bloom and quiet prompts.

## M19 • The rabbits invite Mira to a picnic
- Start → DÃ NGOẠI. Tap matching food, give one portion to each rabbit in any order, then follow the two pictures to decorate a cake for Mother Rabbit. Home returns to the menu. Replay shuffles requests. No save changes. Left/right to select and Down to choose. Existing Vietnamese praise and thanks clips only.
- Godot 4.8 rendered Mac and headless passes with simulated touch and mouse including repeated selection, hint, replay, exit and rescue start. Run Godot with `--headless --max-fps 60 --quit-after 900 --path . res://tests/picnic.tscn` and check for PICNIC PASS. Five RefCounted shutdown warnings also reproduce when going directly to rescue. Mac renders in ignored build/picnic_*.png.
- bash tools/check.sh before and after returned 31 passed, identical 14 failures. Follow up separately on obsolete automatic lightning, creature and route expectations, then recheck family placement. Do not restore auto-casting to pass old tests.
- Next playtest with Mira: does she understand who still needs food without a grown-up pointing? If she likes it, try a turn-taking rhythm game with these friends.

## Earlier M18 handoff
Keep existing audio and original creature save keys. New models are in assets/critters and assets/quaternius. See THIRD_PARTY_ASSETS.md for licenses.
Gemini Neon owns character and rabbit models, rig, hammer, world and terrain work, base animator, screenshots, recording and release. Codex has finished M7a and the optional M10 motion mode in separate files. The regular launch still uses Gemini’s animator. Do not disturb active work. Run `bash tools/handoff.sh` before editing.

Next run M7b when the Mac is idle on the integrated model. Compare the two launchers before changing the default. See [motion instructions](docs/CARTOON_MOTION.md) and [measurements](docs/PERFORMANCE.md). The existing standalone app may predate source changes.

## Latest checks
- M18 adds rigged Spider, Frog and Bee, four textured tree variants and a clear sightline through foliage. The old cloud and simple tree assets are retained for history. Use README's ValleyTour command with `-- friends` to reproduce the before and after shots in build/valley.
- Both modes passed 45 acceptance checks and 15 play checks. The new tests sample animated bone rotations on the bound meshes, verify each rescue and check friendly state on restoration. FollowGuide reached the reunion. The standalone release and M7b measurements still need refreshing.

## Earlier valley checks
- M17 passed 38/38 acceptance and 12/12 play checks in both modes. Camera missed zero of 5,940 samples per mode. Each den has a walkable path and a ridge blocking its direct sightline home. The four rabbits have separate places behind the open gate.
- FollowGuide completed the reunion with cardinal movement and pauses using only the visible butterfly. GameplayDemo also reached the reunion headlessly. See README for reproduction. Local renders in build/valley are ignored by Git.
- One 60-second M17 run at 1280 × 720 on the 5500M averaged 41.1 FPS. Median frame 17.48 ms, p95 31.53 ms, p99 115.44 ms. First frame took 12.68 s. This covers the first minute of the new route. M7b still needs repeated idle launches and stall analysis. Release owner should rebuild after integration.

## Earlier spell checks
- M16 passed 11 rendered spell checks in an isolated Godot project and 8 headless checks in the shared checkout. Seven test shots in local build/spell-preview. Run [SpellCheck](docs/ARCHITECTURE_AND_WORKFLOW.md) to reproduce. The standalone app still needs a release rebuild and profiling with effects active.
- Both modes passed 34/34 acceptance checks including the arrow-only reunion. Camera framing sampled feet and head height over 2,719 frames per mode with zero misses. This does not test occlusion.
- Both passed 12/12 supplemental checks. Cartoon motion passed 6/6 skin and pose checks after adapting to the new embedded clips. The base animator and model are unchanged.
- Native gold ring, stars and butterflies selected for visibility. Effekseer worked in the isolated Mac benchmark. See [repeatable checks and limitations](docs/PLAY_CHECKS.md). Release owner should rebuild the regular app after integration.

## Earlier motion preview
- The isolated cast snapshot passed 33 gameplay checks with cartoon motion and six binding/pose checks. Verified idle, walk, run, hover, horizontal flight and a midair hammer cast in renders.
- Same-model performance comparison on the preceding snapshot improved from 22.5 to 36.7 FPS. The separate 60-bone cartoon preview averaged 27.1 FPS with background work running. Long stalls remain. No release export or changes to Gemini's assets were made in this pass.

## Historical pre-swap checkpoint
- `bash tools/check.sh -- --report` passed 33/33. One arrow-key route through all three rescues, plus 24 state-level permutations. Previous audio resource shutdown errors cleared in this run.
- `bash tools/export_mac.sh` completed. Godot regenerated Effekseer framework metadata. System codesign verified the complete local bundle. The app is ignored by Git. Rebuild after a model change.
- Standalone `--smoke` rendered 90 frames at 34.1 FPS at spawn. Engine start to first frame took 18.08 s. The screenshot tour averaged 17.7 FPS with synchronous PNG writes and other processes active. Neither result represents an isolated full gameplay benchmark.
- Butterfly hints use captions, chimes and existing rabbit calls. No new recorded lines. The gameplay MP4 is historical.

## Queue
- [x] M1 P0 • Protect original save during replay, confirm deletion, keep backup, isolate tests, cancel stale speech.
- [x] M2 P0 • Bring Mother outside, reframe camera, improve color, paths, terrain, tree silhouettes, water and family reunion. Inspect actual renders.
- [x] M3 P1 • Butterfly leads toward a rabbit and back, contextual Vietnamese hints, distinct rabbit greetings and expressive Mira.
- [x] M4 P1 • Flight stars, birds, trail, magical garden, apple tree, fish, windmill, cloud and musical mushroom reactions. Respect reduced motion.
- [x] M5 P1 • Input-driven reunion, persistence and accessibility regressions, cleanup diagnostics, performance and offline macOS distribution.
- [x] M7a • Optimize render path. 60 s at 22.5 → 36.7 FPS, p95 46.85 → 30.36 ms on the same pre-swap snapshot.
- [x] M10 • Play Mira Cartoon.command uses local KayKit motion and custom cartoon hero poses on the 60-bone cast skeleton. Base animator stays independent.
- [ ] M7b P1 • Profile startup and movement with the final rig on an idle Mac. Compare three launches and a repeatable 60-second route without PNG writes. Log frame times and optimize measured bottlenecks.
- [ ] M8 P2 • Polish art and motion after the rig settles. Check face and hand poses, foreground trunk popping, tree branches and water reflections. Add a flower gift to Golden’s greeting, improve grass response and check reduced motion across all effects.
- [ ] M9 P2 • Refresh the recording and captures after integration. Verify each new voice caption against any authorized recordings before adding dialogue.
- [ ] M6 • Family playtest with Mira. Observe whether she follows the butterfly, recognizes herself and chooses to replay. Keep observations private.

## Parallel gameplay work

From the [six-tool clip](https://www.tiktok.com/@neothebuilder/video/7718497406538534157). Tested in isolation then integrated with the committed valley. Revisit the flat navigation surface if the terrain gains elevation.

- [x] M11 • Compare [Effekseer](https://github.com/effekseer/EffekseerForGodot4) and native Godot on a single rescue. Keep the moving lightning beam. Try a bubble opening into gold stars and butterflies. Verify GL Compatibility and exported Mac playback, reduced motion, p95 frame time and repeated casts. Keep the native fallback.
- [x] M13 • Test [Jolt](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html) on a ball and fallen apple. Verify fence and tree collisions, bounded speed and recovery with no obstruction to Mira.
- [x] M14 • Build a [Godot navigation](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationmeshes.html) test course with trees, gates and a bridge. Verify three followers, unreachable targets and stalled progress. Bake the actual walkable surfaces after the new terrain stabilizes.
- [x] M15 • Run keyboard-only rescue and camera visibility checks on the new scene before release. Compare both launchers. Keep Terrain3D evaluation with the world owner. Defer Voxel Tools until digging or building is a gameplay goal.

- [x] M16 • Effekseer charge, impact, lift, flight and fireworks. Hammer coils, three-color wake, rising hearts and seven-band reunion rainbow. Verify cleanup, quiet save restore and reduced motion.

- [x] M17 • Expand playable bounds from 84 × 72 to 128 × 112. Use Quaternius plants and rocks alongside KayKit, turn the three routes around solid ridges, fix the family layout and make guide, camera, gameplay demo and tests follow the new world.

- [x] M18 • Replace three cloud encounters with animated CC0 animals. Add web, bubble trail, stolen sunflower and friendly transformations. Replace the main interactive trees with Quaternius canopies and keep Mira visible.

## Resume
Open this folder in your editor and say “Read AGENTS.md and BACKLOG.md. Take over the active task, inspect local changes, then implement and verify only the items Thuc has authorized. Update the baton as you go.”
