# Rainbow Train · Asset Provenance & Credits

All new assets added by this branch live strictly under `activities/train/assets/` with zero external runtime network dependencies.

## Newly Added Third-Party Assets

| Asset | Creator / Source | License | Local Files & SHA-256 | Modifications & Notices |
|---|---|---|---|---|
| **Train Kit (GLB format)** | **Kenney** ([kenney.nl/assets/train-kit](https://kenney.nl/assets/train-kit)), fetched via pinned GitHub mirror [`shorepine/kenney@3694c68`](https://github.com/shorepine/kenney/tree/3694c6879e487c108f55677be7dd2ca75b07cc3b/3d/train) because `kenney.nl` returns HTTP 403 to CLI fetchers | [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) (copy in `activities/train/assets/Kenney-CC0.txt`) | `activities/train/assets/train-locomotive-a.glb` (`8dfe9d20667c1534652286149fb0e1639ff48975a4187d3ad2fd956add0bba2a`, 151 KB)<br>`activities/train/assets/train-locomotive-passenger-a.glb` (`fc4eddc8056dd838747fa5cc4a2aae7f94379c00d202d2048461573887e371f3`, 117 KB)<br>`activities/train/assets/train-locomotive-passenger-b.glb` (`874203faec1a078fdf88ee202ecdf9bc007867dc5f432e840329fae1d769e779`, 126 KB)<br>`activities/train/assets/track-detailed.glb` (`b56cab0c6cf54ea1e3e3dbdffc06995b7a432db41ee39bf063d54b171f937351`, 13 KB)<br>`activities/train/assets/Textures/colormap.png` (`e264660f3fc9ecbd642bdb7fb7b7dc10755a061560a66651baf48274c729af09`, 12 KB) | Unmodified GLB meshes and colormap texture (~420 KB total). Scaled and rotated at runtime in Godot (`train_carriage.gd`, `main.gd`); hinged rule-cue door panels, boarding mats, and observation window frames are attached as sibling `Node3D` props. No attribution legally required under CC0; credited here for provenance. |

## Reused Existing Approved Project Assets (Read-Only Reference)

| Asset | Project Path | License | Usage & Verified Clips |
|---|---|---|---|
| **Mira 3D Character** | `res://assets/models/mira.glb` via `MiraController` | Family / Private (local only) | Composed with `allow_powers = false` and hammer hidden (`set_hammer_visible(false)`). |
| **Cartoon White Rabbit** | `res://assets/models/rabbit_white.glb` | Family / Private + CC0 KayKit animations | Used as the single passenger model family across all three rules (so fur color never creates a conflicting cue). Plays **only** supplied baked clips: `Idle_A`, `Walking_A`, `Waving`, `Cheer`. Zero manual bone posing, rigging, or keyframing. |
| **Crystal River Scenery** | `res://assets/kaykit/buildings/blue/building_watermill_blue.gltf`, `waterlily_A.gltf`, `waterplant_B.gltf`, `hills_A_trees.gltf`; `res://assets/quaternius/{CommonTree_3,CommonTree_5,CherryBlossom_5,Bush_Common_Flowers,Flower_3_Group,Rock_Big_1}.gltf` | CC0 1.0 | Unmodified background scenery placed cleanly outside the walkable platform. |
| **Shaders, UI Icons & SFX** | `res://shaders/{terrain,water}.gdshader`, `res://assets/ui/{chief.png,home_icon.svg,replay_icon.svg,gear_icon.svg,arrow_*.svg}`, `res://assets/audio/sfx/{rabbit_hop,land_soft,impact_wood_light_000,flower_bloom,stone_chime,reunion_fanfare,bird_chirp,cheer}.*` | Project / CC0 1.0 | Reused directly via existing paths and `AudioManager`. |

## Station props

The hats, travel labels, platform surface, bench and bell use local procedural materials or geometry. Doors reuse the Kenney Fantasy Town door leaf with a brass porthole. See [shared credits](../../../THIRD_PARTY_ASSETS.md) for the unmodified Poly Pizza models, licenses, authors and runtime changes. Keep the credits with both exports.

| File | SHA-256 |
|---|---|
| suitcase.glb | 362207d61cd72074040ed29b7c1f42991370388464589d07ad0ca8095aa816a5 |
| rainbow.glb | 9987ba9c5d25df4dc5cc23120c013dbaefbedffc6ad3db67c4dc7dfc61bbd2d1 |
