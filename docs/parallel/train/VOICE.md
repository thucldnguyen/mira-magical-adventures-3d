# Rainbow Train · Voice Cue Manifest (For Astra & Thuc Review)

**Status:** No ElevenLabs calls were made. All Rainbow Train voice cues are currently **missing** on disk (`assets/audio/vi/train.*.mp3` do not exist). `AudioManager` registers `train.color`, `train.shape`, and `train.size` in `VOICE_MANIFEST` (and Astra will add `train.bell` when enabling speech); until then `AudioManager` honestly reports `has_audio = false` without pretending to speak, ducking music, or substituting another voice.

When Mira deliberately taps **Labrador** (or presses `H`):
- While unboarded passengers remain, Labrador requests `train.color`, `train.shape`, or `train.size` and pulses the active **mode pedestal** when audio is missing (never highlighting the answer door).
- On completion (both passengers seated), Labrador requests **`train.bell`** and pulses the **Train Bell** (aligned with the bell visual hint instead of `home.exit`).

## Cue Table

| Cue ID | Trigger | Exact Proposed Vietnamese | Speaker | Local Path & Status | Cancellation Rule |
|---|---|---|---|---|---|
| `train.color` | One-time welcome if clip exists & `rule == "color"` (first visit only); or deliberate Labrador tap / `H` in Color mode while passengers remain unboarded | “Con đưa bạn đến toa tàu cùng màu với chiếc mũ nhé!” | Chú Labrador | `res://assets/audio/vi/train.color.mp3` — **MISSING** | Cancel immediately on Mira movement (for welcome), mode switch, Home/Esc exit, or Replay. |
| `train.shape` | Deliberate Labrador tap / `H` in Shape mode while passengers remain unboarded | “Con tìm cửa toa tàu có hình giống chiếc va li nhé!” | Chú Labrador | `res://assets/audio/vi/train.shape.mp3` — **MISSING** | Cancel immediately on mode switch, Home/Esc exit, or Replay. |
| `train.size` | Deliberate Labrador tap / `H` in Size mode while passengers remain unboarded | “Bạn nhỏ vào cửa nhỏ. Bạn lớn vào cửa lớn.” | Chú Labrador | `res://assets/audio/vi/train.size.mp3` — **MISSING** | Cancel immediately on mode switch, Home/Esc exit, or Replay. |
| `train.bell` | Deliberate Labrador tap / `H` after all passengers are seated (aligned with the Train Bell pulse) | “Cả hai bạn đã lên tàu rồi! Con đi rung chuông để tàu chạy nhé!” *(proposed for Astra & Thuc wording review)* | Chú Labrador | `res://assets/audio/vi/train.bell.mp3` — **MISSING** (needs manifest entry + recording) | Cancel immediately on mode switch, Home/Esc exit, or Replay. |

## Wording vs. Visual Cue Audit (Flagged for Astra)

1. **`train.color`** (“toa tàu cùng màu với chiếc mũ”):
   - Visual cue: Each passenger wears a prominent patterned hat (`blue_waves` or `gold_dots`) matching the carriage door swatch and boarding mat. Both color AND secondary pattern match so color vision is not required. Wording aligns well with the visual cue.
2. **`train.shape`** (“cửa toa tàu có hình giống chiếc va li”):
   - **Discrepancy note for Astra:** The brief mentions a “circle or triangle suitcase badge matching a door emblem” while the draft Vietnamese line refers to the shape of the **suitcase itself** (“hình giống chiếc va li”). To keep speech and visuals aligned, our implementation builds **both** the suitcase silhouette itself (round circular hatbox suitcase vs. triangular prism suitcase) **and** its matching emblem badge to match the door emblem. Please confirm with Thuc whether to keep the current wording (“hình giống chiếc va li”) as-is (which now matches the shaped suitcases directly) or mention the badge.
3. **`train.size`** (“Bạn nhỏ vào cửa nhỏ. Bạn lớn vào cửa lớn.”):
   - Visual cue: Small rabbit (`scale = 0.46`) and large rabbit (`scale = 0.90`) of the same white rabbit family, with equal coral-red plain doors differing strictly in relative door size (`0.72×1.00` vs `1.36×1.92`). Wording matches the visual cue 1:1.

## Anti-Nagging Verification

- Zero idle, proximity, mismatch, held-key, or periodic voice reminders.
- `AudioManager.clear_dialogue_queue()` and `labrador.stop_speech()` are invoked on `go_home()`, `replay_trip()`, and `select_rule()`.
