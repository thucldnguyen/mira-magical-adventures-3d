# Mira’s Magical Adventures 3D
## Episode 1 · Mira và ba chú thỏ đi lạc

A warm, offline, playable 3D superhero adventure built in **Godot 4.8-stable** for a three-year-old playing on a MacBook keyboard.

Mira starts as a superhero from the very first second with **freely steerable 3D flight** and a **branching lightning magic hammer** — both usable on demand and with gentle one-key assistance.

---

## Agent handoff

Open this same local folder in Codex, Gemini Antigravity or Cursor. Run `bash tools/handoff.sh` for the [shared rules](AGENTS.md), [live backlog](BACKLOG.md), latest commits and pending edits. State survives an abrupt provider cutoff as soon as it is written to disk. There is no account integration or automatic provider switch.

## Quick Launch (macOS)

1. Double-click **`Play Mira 3D.command`**. It prefers the local standalone **`build/Mira3D.app`** when current and runs newer source with Godot.
2. Press any arrow key to start exploring Rainbow Valley immediately!

You can also run from Terminal:

```sh
./"Play Mira 3D.command"
```

Or open the project directly in Godot 4.8-stable:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

---

## Controls

| Input | Action |
|---|---|
| **Arrow keys** (or WASD) | Move in the corresponding screen direction (right hand). Instant stop on release. |
| **Space** (single press) | Toggle superhero flight (left hand — take off / hover / safe landing). Key-repeat is ignored. |
| **Z / F / Left Shift** (or X / C / E / Q / Enter) | Fire branching lightning from Mira’s magic hammer (left hand — works on ground and midair!). |
| **Arrows alone** | Complete the entire episode! Holding against a tree bumps & detours; holding toward the shallow stream triggers gentle assisted flight; pausing near closed Magic Flowers or guarded rabbits triggers assisted lightning. |
| **Esc** or **P** or **⚙ Bố Mẹ** | Open Parent Controls (volumes, reduced motion, assist strength, captions, replay, reset, quit). |

---

## Rainbow Valley · Thung Lũng Cầu Vồng

Follow the orange and purple butterfly to a missing rabbit. Stop nearby to let the hammer help, then follow the butterfly back. The butterfly never takes control. Flying through a golden star plays a chime. Try casting near trees, water, the windmill and empty grass.

Rainbow Valley spans 128 × 112 playable metres. Three trails curl around pine ridges that hide the cottage from the lost rabbits. The butterfly follows the trail on foot and points directly to the goal in flight.

- **Mother Rabbit’s Cottage** has a sliding gate, three mats and a place beside the babies for Mother.
- **White Rabbit** is in the northwest clearing. Head west from the cottage, turn north at the mushrooms, then follow the red caps west and north around the rock walls.
- **Golden Rabbit** is beyond Crystal River. Cross the bridge, turn south at the yellow flowers, then east and north to the pink blossom trees.
- **Gray Rabbit** is in the southwest. Take the first southbound path west of the cottage, follow the sunflowers past the windmill and head west, then south into the sheltered meadow.

A spider spins silk beside White Rabbit, a frog blows bubbles around Golden Rabbit and a bee carries off a sunflower near Gray Rabbit. Stop near each animal or press Enter to help it become friendly. The spider turns purple and drops its web, the frog waves and releases the bubble, and the bee returns the flower.

Rescue the three rabbits in **any order** and bring them home in **any grouping** (`1+1+1`, `1+2`, `2+1`, or all `3` together). After the rainbow reunion celebration, the entire valley stays playable with both powers unlocked and repeatable environmental magic!

---

## Requirements & Pinned Versions

- **Target Hardware**: 2019 Intel MacBook Pro (Intel Core i9-9880H, AMD Radeon Pro 5500M / Intel UHD 630, 16 GB RAM, macOS)
- **Engine**: Godot **4.8-stable** (`4.8.stable.official.6b1d9928d`, `gl_compatibility` renderer, integrated **Jolt Physics**)
- **3D Authoring**: Blender **4.5.13 LTS**
- **Optional VFX Plugin**: EffekseerForGodot4 **1.80.5.1** (tested & verified; see [docs/ARCHITECTURE_AND_WORKFLOW.md](docs/ARCHITECTURE_AND_WORKFLOW.md))
- **Offline Play**: 100% offline. No internet connection, API keys, or cloud services required.

---

## Running Automated Tests & Captures

```sh
# Mandatory automated acceptance suite (24 rescue combos, persistence, tree problem, flight, lightning, reactions)
bash tools/check.sh -- --report

# Follow the butterfly alone, with no advance knowledge of the routes
/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 res://tests/FollowGuide.tscn

# Local valley and family previews in build/valley, with saves disabled
/Applications/Godot.app/Contents/MacOS/Godot --fixed-fps 60 --resolution 1280x720 res://tests/ValleyTour.tscn -- friends

# Rendered 1280x720 screenshot suite + real FPS/memory profiler
/Applications/Godot.app/Contents/MacOS/Godot --path . --resolution 1280x720 res://scenes/CaptureSuite.tscn
```

---

## Local Mac build

Run `bash tools/export_mac.sh` with Godot 4.8 and the macOS release template installed. This checkout also has a verified local template in ignored build storage. The script signs for this Mac and verifies the complete bundle. Test with `"build/Mira3D.app/Contents/MacOS/Mira's Magical Adventures 3D" -- --smoke` for 90 frames without loading or writing progress. Re-export after model or code changes. The app is local and ad hoc signed.

## Troubleshooting & Replay

- **Replay Episode**: Press **Esc** (or click **⚙ Bố Mẹ** in the top-right) and click **Chơi thử (không lưu)** to play temporarily. **Về bản lưu** restores your saved session, as does a relaunch. **Xóa lưu** asks for confirmation and removes progress and its backup.
- **Save Location**: Atomic JSON save stored at `user://mira3d_save.json` (`~/Library/Application Support/Godot/app_userdata/Mira's Magical Adventures 3D/mira3d_save.json`).
- **Reduced Motion**: Toggle **Giảm chuyển động (Reduced Motion)** in Parent Controls to soften particles, lightning jitter, and ambient motion while keeping full visual clarity.
- **Missing Voice Lines**: 32 authorized Vietnamese recordings are bundled locally. Butterfly area hints use captions and chimes with existing rabbit calls. Two additional lines (`takeoff` "Bay lên nào!" and `tree_detour` "Mira ơi, mình đi vòng qua cái cây nhé!") display Vietnamese captions with gentle chimes offline; see `tools/voice_manifest.json` and `tools/generate_missing_voices.py` (dry-run only by default, never spends credits automatically).

---

## Documentation & Evidence

- [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md) — Asset provenance & licenses
- [docs/ARCHITECTURE_AND_WORKFLOW.md](docs/ARCHITECTURE_AND_WORKFLOW.md) — System architecture, Effekseer evaluation & asset workflow
- [artifacts/test-results/automated_results.md](artifacts/test-results/automated_results.md) — Automated acceptance test results
- [artifacts/test-results/performance_report.md](artifacts/test-results/performance_report.md) — Real rendered FPS & memory measurements
- [artifacts/screenshots/](artifacts/screenshots/) — 12 real in-game screenshots
- [artifacts/gameplay/mira_3d_gameplay.mp4](artifacts/gameplay/mira_3d_gameplay.mp4) — Original pre-update recording with game audio
