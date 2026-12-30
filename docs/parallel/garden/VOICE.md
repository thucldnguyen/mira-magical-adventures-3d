# Little Garden (`garden`) — Vietnamese Voice & Audio Audit (Round 2)

No paid voice generation was run in this branch. All Labrador help cues in `activities/garden/main.gd` call `AudioManager.play_dialogue(...)` only when the child deliberately taps the Labrador button (or presses `H`) and never on idle timers, retries, or repeated proximity.

## Candidate Voice Cues

| Key | Trigger (Deliberate Help Only) | Speaker | Proposed / Existing Vietnamese Text | Current Disk Status | Cancellation / Safety Rules |
|---|---|---|---|---|---|
| `garden.seed` | Child taps Labrador when no beds are dry or ripe (demos both seed crates visually) | Labrador | `"Con mang hạt giống đến chỗ đất mềm nhé!"` (wired in `AudioManager.VOICE_MANIFEST`) | **MISSING** (`res://assets/audio/vi/garden.seed.mp3` not on disk) | Cancelled immediately on Home / next help tap (`AudioManager.clear_dialogue_queue()`). |
| `garden.water` | Child taps Labrador when at least one bed is `"dry"` (demos watering can visually) | Labrador | `"Con mang bình tưới đến gần cây nhé!"` (wired in `AudioManager.VOICE_MANIFEST`) | **MISSING** (`res://assets/audio/vi/garden.water.mp3` not on disk) | Cancelled immediately on Home / next help tap. |
| `garden.harvest` | Child taps Labrador when **any** bed is `"ripe"` (Carrot **or** Corn — 100% crop-neutral in `main.gd`, demos harvest basket visually) | Labrador | **Recommend crop-neutral wording** when Astra updates manifest/audio: `"Cây chín rồi! Con đến gần để thu hoạch vào giỏ nhé!"` *(replaces carrot-only text in `AudioManager.VOICE_MANIFEST` so one line covers both carrot and corn)* | **MISSING** (`res://assets/audio/vi/garden.harvest.mp3` not on disk) | Crop-neutral trigger covers both Carrot and Corn identically. Cancelled immediately on Home / next help tap. |

## Non-Voice Procedural SFX Used

All immediate interaction feedback (seed pickup, planting thump, water stream trickle, sprout pop, harvest pluck, basket landing bounce, gentle chime) works cleanly without voice files via existing `AudioManager.play_sfx(...)`.
