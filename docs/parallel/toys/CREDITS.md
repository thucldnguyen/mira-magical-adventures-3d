# Missing Toys (`activities/toys`) Asset Provenance

All assets used by Game 4 (Missing Toys) are stored locally inside this repository with project-relative `res://` paths and zero runtime network dependencies.

## New Third-Party Asset Added in `activities/toys/assets/`

| Asset | Creator / Source | License | Local File & Size | Verification & Modifications |
|---|---|---|---|---|
| **Sports Car (Toy Car)** | Quaternius via [Poly Pizza](https://poly.pizza/m/1mkmFkAz5v) ([Original GLB](https://static.poly.pizza/34db1344-31cc-49ac-bc46-c055f68e39ca.glb)) | [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) | `activities/toys/assets/toy_car.glb` (171 KB) | SHA-256 `bbb1c718d2aaf5f4344e9fb2cd66d8332a998a515b09ddd4dfa14698d787124e`. Unmodified GLB; runtime scaling (`0.35`–`0.46`) and orientation (`yaw 32°`) only. Static toy prop (no animal rig). |

## New Original UI & Illustration Assets in `activities/toys/`

| Asset | Creator | License | Local File | Usage |
|---|---|---|---|---|
| **New Round Icon** | Original SVG authored for Missing Toys | Original / Family Private | `activities/toys/assets/new_round_icon.svg` | Illustrated green New Round HUD button (distinct from Watch Again and Labrador help). |
| **Activity Menu Card** | Pending Antigravity `image-generator` (`gemini-nano-banana-3` returned HTTP 503 `UNAVAILABLE`) | Pending | `activities/toys/card.png` (**not yet created**) | No placeholder or gameplay substitute shipped per branch contract. Home auto-discovers `activities/toys/main.tscn` once `card.png` is added. |

## Reused Approved Project Assets

| Asset | Source / Provenance | Local Path | Actual Clips / Usage |
|---|---|---|---|
| **Mira Superhero** | Approved canonical local rig (`THIRD_PARTY_ASSETS.md`) | `assets/models/mira.glb` via `MiraController` | `allow_powers = false`, hammer hidden, supplied walking/idle/celebrate clips. |
| **White Rabbit Owner** | Approved family rabbit (`THIRD_PARTY_ASSETS.md`) | `assets/models/rabbit_white.glb` | Verified supplied clips ONLY: `Idle_A`, `Waving`, `Cheer`. Never manually posed or keyframed. |
| **Toy Ball** | Existing project prop (`THIRD_PARTY_ASSETS.md`) | `assets/models/ball.glb` | Starting toy prop (no licensed full teddy prop was available locally; no newly modeled animal created). |
| **Woven Basket** | Existing project prop (`THIRD_PARTY_ASSETS.md`) | `assets/models/picnic_basket.glb` | Identical base for all baskets and miniature variant displays, paired with procedural opaque hinged lid geometry. |
| **Sunny Cottage Grove Scenery** | KayKit Medieval Hexagon Pack 1.0 (CC0 1.0) & Quaternius Stylized Nature MegaKit (CC0 1.0) | `assets/kaykit/buildings/red/building_home_B_red.gltf`, `building_well_red.gltf`, `assets/kaykit/decoration/nature/hills_A_trees.gltf`, `assets/quaternius/{CherryBlossom_5,CommonTree_3,CommonTree_5,Bush_Common_Flowers,Rock_Big_1,Flower_3_Group}.gltf` | Background grove framing strictly outside the play strip; zero sightline occlusion. |
| **HUD & Audio** | Existing project UI & SFX (`THIRD_PARTY_ASSETS.md`) | `assets/ui/{chief.png,home_icon.svg,replay_icon.svg,gear_icon.svg,arrow_*.svg}`, `assets/audio/sfx/{rabbit_hop,impact_wood_light_000,impact_wood_light_001,bird_chirp,flower_bloom,cheer,stone_chime}` | Shared word-free HUD icons and gentle SFX; no substitute voice clips used. |
