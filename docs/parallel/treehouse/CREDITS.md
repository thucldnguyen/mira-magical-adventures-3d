# Treehouse Asset Provenance & Credits

All new assets for Activity 6 (`treehouse`) live under `activities/treehouse/assets/` and are stored locally with zero runtime network dependencies. Existing approved characters, nature props, shaders, and audio are reused from `res://assets/`.

## New Local Assets (`activities/treehouse/assets/`)

### 1. Kenney Fantasy Town Kit 1.0
- **Author**: Kenney (`https://kenney.nl/assets/fantasy-town-kit`)
- **License**: CC0 1.0 Universal (`https://creativecommons.org/publicdomain/zero/1.0/`), copy preserved in `activities/treehouse/assets/Kenney-CC0.txt`.
- **Source mirror**: Pinned GitHub mirror `ETdoFresh/kenney.nl` at commit `45df48c4d45f8716216b1a9e22df0b69cd9f5932` (`fantasy-town-kit-1.0/Models/GLTF format/`), because `kenney.nl` returns HTTP 403 to scripted downloads.
- **Modifications**: None to GLB files (unmodified binary GLBs). Runtime scaling, positioning, and translucent ghost material overrides applied in `activities/treehouse/treehouse_builder.gd`.
- **Files & SHA-256**:
  - `planks.glb` — `7bbd422d0edcf009dd5c2cfa7d887f2ae5fc1e43dc39c9b5bc0c008ac0933f75` (treehouse platform deck)
  - `roofHighGableDetail.glb` — `fb06db95a7ae1e7be207293b447e0cbeaf0d00205441bb608064155afd10ebc9` (treehouse pitched roof)
  - `wallWoodWindowRound.glb` — `7c8fead12eb0b62b16a94053370f1e5242bfd619a7dbdf2515e9adec45ad3740` (treehouse front window wall)
  - `pillarWood.glb` — `16efd141af694f54bd42c36d0983a2ea2ac446fcbd467de64c8c84a078192792` (support stilts, upper corner posts, bunting pole)
  - `wallWood.glb` — `b00a71e0174f222659bb0c2cd18a35efadc5f0e8e35e3ab3f184115899e34f07` (support frame back/right walls)
  - `wallWoodDoor.glb` — `48c11aad755890add1055eb1f56daf1bbbbd93bc1fea6c3958aacc17a345278e` (support frame left doorway wall)
  - `bannerRed.glb` — `04f73fccda4156dc06233f7de46eb174fc32f64adb2772d42fa1f8530893972f` (bunting decoration)
  - `bannerGreen.glb` — `aed2aa7fef3f3dcb7975a61464de77c1a58fb065af756b76781190fb50d8087b` (bunting decoration)
  - `lantern.glb` — `dbf0ba6c3d52afff7b3de5eafb30b143a38f4ebe1626e53d37748d782b3defdd` (porch lantern decoration)

### 2. Kenney Platformer Kit
- **Author**: Kenney (`https://kenney.nl/assets/platformer-kit`)
- **License**: CC0 1.0 Universal (`https://creativecommons.org/publicdomain/zero/1.0/`), copy preserved in `activities/treehouse/assets/Kenney-CC0.txt`.
- **Source mirror**: Pinned GitHub mirror `ETdoFresh/kenney.nl` at commit `45df48c4d45f8716216b1a9e22df0b69cd9f5932` (`kenney_platformerkit/Models/GLTF format/`).
- **Modifications**: None to GLB files (unmodified binary GLBs). Runtime pivot centering and scaling applied in `activities/treehouse/treehouse_builder.gd`.
- **Files & SHA-256**:
  - `ladderLong.glb` — `de5c4aa988a85fdd5f68e86ebfe88e4f132f7b995272876e0db3cbaa3da22449` (treehouse wooden ladder)
  - `crate.glb` — `f38619dc764d56fca1249df4ffc17ff4743408f69b0766ff9ddc63644c14dd50` (flower planter base)
  - `flowers.glb` — `473867d9815bae45f6e4a4ded109abd487443ab62eb6e16a749f2b690fea9a2b` (flower planter blooms)

### 3. Menu Card Illustration (`activities/treehouse/card.png`)
- **Status**: **Pending / Missing** — Antigravity's built-in image generator (`gemini-nano-banana-3`) returned `HTTP 503: No capacity available` during this session. Per `docs/parallel/README.md` item 6, no placeholder or gameplay screenshot was substituted. Once capacity is available, generate a 3:2 painting from `assets/ui/card_picnic.png`, `assets/ui/card_rescue.png`, `assets/ui/start_screen_bg.png`, and `docs/parallel/treehouse/03_decorated.jpg` showing Mira carrying the distinctive pitched roof beside the leafy treehouse and golden hammer.

## Reused Project Assets (No Duplication)

- **Mira (`res://assets/models/mira.glb`) & Hammer (`res://assets/models/hammer.glb`)**: Existing approved character rig and baked clips (`Idle_A`, `Walking_A`, `Running_A`, `1H_Melee_Attack_Chop`, `Cheer`). Hammer hidden except during the gentle placement flourish.
- **Golden Rabbit Resident (`res://assets/models/rabbit_golden.glb`)**: Existing approved family model with baked KayKit clips. Strictly plays supplied clips (`Idle_A`, `Cheer`, `Waving`) — zero procedural bone posing or custom animation.
- **Woodland Clearing Scenery**: Existing Quaternius Stylized Nature MegaKit CC0 (`CommonTree_3.gltf`, `CommonTree_5.gltf`, `CherryBlossom_5.gltf`, `Pine_4.gltf`, `Bush_Common_Flowers.gltf`, `Flower_3_Group.gltf`, `Mushroom_RedCap.gltf`, `Rock_Big_1.gltf`), KayKit Medieval Hexagon Pack CC0 (`hills_A_trees.gltf`), and `res://shaders/terrain.gdshader`.
- **UI & Audio**: Existing `LabradorGuide` (`assets/ui/chief.png`), HUD icons (`home_icon.svg`, `gear_icon.svg`, `arrow_*.svg`), and CC0/original SFX (`rabbit_hop`, `land_soft`, `impact_wood_light_000`, `impact_wood_medium_000`, `transform_sparkle`, `flower_bloom`, `cheer`).
