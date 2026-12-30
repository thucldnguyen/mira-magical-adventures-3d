# Little Garden (`garden`) — Asset Provenance & Credits

This file records every 3D asset created for or reused by Game 3 (`activities/garden/`) so Astra can fold any needed entries into `THIRD_PARTY_ASSETS.md` during integration.

## New Original Project Assets (`activities/garden/models/`)

Generated locally via Blender 4.5.13 LTS (procedural low-poly meshes + matte PBR solid materials tuned for WebGL parity, zero external textures, total `348K` including `.import` metadata):

| File | Size | Purpose | License / Attribution |
|---|---|---|---|
| `activities/garden/models/watering_can.glb` | 80K | Matte turquoise-blue watering can with warm gold rose spout & `SpoutTip` node (Web-glare reduced) | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/models/harvest_basket.glb` | 130K | Open-top woven honey-wicker harvest basket with coral liner and arched handle | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/models/soil_bed.glb` | 32K | Raised wooden soil bed with `SoilMound` mesh for dry-to-moist darkening | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/models/seed_stand.glb` | 22K | Sturdy cedar single-crop seed crate with dark-earth tray (spawned twice so Carrot & Corn choices are large and separated) | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/models/seed_pouch.glb` | 21K | Small tied canvas seed pouch prop | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/models/sprout.glb` | 18K | Dry/fresh green sprout mesh for planted soil beds | Original project asset (Mira 3D, generated locally in Blender) |
| `activities/garden/garden_ground.gdshader` | 1.5K | Calm matte Sunflower Hill clover meadow shader (`specular_disabled`, eliminates Web sand glare) | Original project shader (Mira 3D) |

## Reused Repository Assets (Already Licensed in Repo)

| Asset Path | Source | License | Modifications |
|---|---|---|---|
| `res://assets/models/picnic_m23/carrot.glb` | Kenney Food Kit 2.0 (`https://kenney.nl/assets/food-kit`) | CC0 1.0 | None (reused directly for seed tray sample, ripe crop, and basket produce) |
| `res://assets/models/picnic_m23/corn.glb` | Kenney Food Kit 2.0 (`https://kenney.nl/assets/food-kit`) | CC0 1.0 | None (reused directly for seed tray sample, ripe crop, and basket produce) |
| `res://assets/kaykit/buildings/blue/building_windmill_blue.gltf` | KayKit Medieval Hexagon Pack | CC0 1.0 | None (Sunflower Hill backdrop) |
| `res://assets/kaykit/buildings/neutral/building_grain.gltf` | KayKit Medieval Hexagon Pack | CC0 1.0 | None (Sunflower Hill backdrop) |
| `res://assets/kaykit/decoration/nature/hills_A_trees.gltf` | KayKit Medieval Hexagon Pack | CC0 1.0 | None (distant horizon hills) |
| `res://assets/quaternius/{CommonTree_3,CommonTree_5,CherryBlossom_5,Bush_Common_Flowers,Flower_3_Group,Rock_Big_1}.gltf` | Quaternius Ultimate Stylized Nature | CC0 1.0 | None (open perimeter meadow dressing) |
| `res://assets/models/{mira,sunflower,windmill_blades}.glb` | Existing Mira 3D repository assets | Project asset | None |

## Card Art (`activities/garden/card.png`)

- **Not present yet**: `gemini-nano-banana-3` returned `HTTP 503 (No capacity available)` on all attempts during this run. Per `docs/parallel/README.md`, no screenshot or vector placeholder was committed in its place.
