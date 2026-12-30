# Little Garden (`garden`) — Vietnamese Voice & Audio Audit

No paid voice generation was run in this branch. All Labrador help cues in `activities/garden/main.gd` call `AudioManager.play_dialogue(...)` only when the child deliberately taps the Labrador button (or presses `H`) and never on idle timers, retries, or repeated proximity.

## Candidate Voice Cues

| Key | Trigger (Deliberate Help Only) | Speaker | Proposed / Existing Vietnamese Text | Current Disk Status | Cancellation / Safety Rules |
|---|---|---|---|---|---|
| `garden.seed` | Child taps Labrador when no beds are dry/ripe and Mira is not carrying a seed (demos seed stand) | Labrador (warm playful helper) | `"Con hãy nhặt hạt giống để gieo vào đất nhé!"` (wired in `AudioManager.VOICE_MANIFEST`) | **MISSING** (`res://assets/audio/vi/garden.seed.mp3` not on disk) | Cancelled immediately on Home / Replay / next help tap (`AudioManager.clear_dialogue_queue()`). |
| `garden.water` | Child taps Labrador when at least one bed is `"dry"` (demos watering can or dry bed) | Labrador | `"Con cầm bình tưới nước cho cây lớn lên nào!"` (wired in `AudioManager.VOICE_MANIFEST`) | **MISSING** (`res://assets/audio/vi/garden.water.mp3` not on disk) | Cancelled immediately on Home / Replay / next help tap. |
| `garden.harvest` | Child taps Labrador when at least one **carrot** bed is `"ripe"` (demos ripe carrot bed) | Labrador | `"Con đến gần củ cà rốt để nhổ lên nhé!"` (wired in `AudioManager.VOICE_MANIFEST`) | **MISSING** (`res://assets/audio/vi/garden.harvest.mp3` not on disk) | **Crop guard active**: never requested when only corn is ripe! Cancelled on Home / Replay / next tap. |
| `garden.harvest.corn` *(new proposal)* | Child taps Labrador when a **corn** bed is `"ripe"` and no carrot bed is `"ripe"` | Labrador | `"Con đến gần bắp ngô để hái vào giỏ nhé!"` *(or make `garden.harvest` crop-neutral: `"Cây chín rồi! Con đến gần để thu hoạch vào giỏ nhé!"`)* | **NOT IN MANIFEST / MISSING** | Until Astra wires a corn or crop-neutral cue, `main.gd` shows the silent visual Labrador demo ring over the ripe corn bed without playing the carrot-specific line. |

## Non-Voice Procedural SFX Used

All immediate interaction feedback (seed pickup, planting thump, water stream trickle, sprout pop, harvest pluck, basket landing bounce, gentle chime) works cleanly without voice files via existing `AudioManager.play_sfx(...)`.
