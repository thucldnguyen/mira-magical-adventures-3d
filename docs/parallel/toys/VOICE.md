# Missing Toys (`activities/toys`) Voice Manifest for Astra

No ElevenLabs calls were made. No substitute narrator or mismatched audio clips are played. Labrador waits for a deliberate tap or `H` key and stays silent on idle, proximity, wrong basket, or movement.

| Cue ID | Trigger | Exact Vietnamese Text | Speaker | Expected Local Path | Status | Cancellation & Nonverbal Fallback |
|---|---|---|---|---|---|---|
| `toys.find` | Deliberate Labrador tap or `H` during `SEARCH` phase | “Con đến gần một chiếc giỏ để mở nắp nhé!” | Chú Labrador | `res://assets/audio/vi/toys.find.mp3` | **MISSING** (in `AudioManager.VOICE_MANIFEST`, MP3 not yet generated) | Cancelled immediately on opening any basket, Watch Again, variant switch, or Home/Esc. Nonverbal fallback: gently bobs **all** closed baskets identically — never reveals the answer. |
| `toys.watch` | Reserved ONLY when a licensed teddy prop is active during `SHOW_TOY` / `HIDE_FLIGHT` | “Con nhìn xem bạn Gấu Bông trốn ở đâu nhé!” | Chú Labrador | `res://assets/audio/vi/toys.watch.mp3` | **MISSING** (gated OFF while `ball` / `toy_car` are active per brief) | Cancelled immediately on player movement, phase end, or Home/Esc. Never played for non-teddy toys. |
| `home.exit` | Deliberate Labrador tap or `H` during `FOUND` phase (after reunion) | “Con chạm vào hình ngôi nhà để chọn trò khác nhé!” | Chú Labrador | `res://assets/audio/vi/home.exit.mp3` | **MISSING** (shared playground cue) | Cancelled immediately on New Round, variant switch, or Home/Esc. Help action never starts a new round. |

## Optional Future Cues for Thuc & Astra Review

Because no licensed full teddy prop was available locally, Missing Toys starts with the existing ball (`ball.glb`) and rotates in the CC0 Quaternius toy car (`toy_car.glb`). If Thuc wants spoken watch-cues for those two toys (or adds a licensed teddy prop later to enable `toys.watch`), Astra can review these candidates before any synthesis:

| Candidate ID | Trigger | Proposed Vietnamese Text | Speaker | Notes |
|---|---|---|---|---|
| `toys.watch.ball` | Optional first ball hide | “Con nhìn xem quả bóng trốn ở đâu nhé!” | Chú Labrador | Not referenced in code yet (no `audio_manager.gd` edits on this branch). |
| `toys.watch.car` | Optional first toy car hide | “Con nhìn xem chiếc xe đồ chơi trốn ở đâu nhé!” | Chú Labrador | Not referenced in code yet. |
