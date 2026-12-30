# Treehouse Voice Manifest & Handoff for Astra

No ElevenLabs synthesis was performed. Labrador waits silently for a deliberate tap or `H` press (zero unsolicited welcomes, idle prompts, retry reminders, or held-key coaching).

| Cue ID | Trigger | Speaker | Exact Proposed Vietnamese Text | Local File & Status | Visual Fallback (No Spoilers) | Cancellation Rule |
|---|---|---|---|---|---|---|
| `treehouse.fit` | Deliberate Labrador tap or `H` while fewer than 4 wooden parts (`platform`, `ladder`, `window`, `roof`) are placed | Chú Labrador | “Con mang miếng gỗ đến chỗ có hình giống nó nhé!” | `res://assets/audio/vi/treehouse.fit.mp3` — **MISSING** (already registered in `AudioManager.VOICE_MANIFEST`, awaiting Astra/Thuc approval & ElevenLabs batch) | If hands empty: gently pulse all remaining wooden supply pieces. If carrying a wooden piece: gently pulse **all** remaining empty silhouettes equally (never revealing the single matching socket). | Cancelled immediately on successful placement (`AudioManager.cancel_line("treehouse.fit")`), on Home/Esc (`labrador.stop_speech()` / `AudioManager.clear_dialogue_queue()`), or when Mira starts moving if a welcome were ever active. |
| `treehouse.decorate` | Deliberate Labrador tap or `H` after all 4 parts are placed | Chú Labrador | “Con chọn đồ trang trí mang đến trước nhà cây nhé!” *(proposed wording for Thuc/Astra review)* | `res://assets/audio/vi/treehouse.decorate.mp3` — **MISSING** (not yet in shared `AudioManager.VOICE_MANIFEST`; Astra owns shared manifest & audio) | If hands empty: gently pulse the available decoration stands and show the porch ring. If carrying a decoration: pulse the porch decoration ring. Matches the decoration cue 1:1. | Cancelled immediately on decoration placement (`AudioManager.cancel_line("treehouse.decorate")`) or on Home/Esc (`labrador.stop_speech()`). |

## Notes for Astra & Thuc
- **Round 2 alignment**: Post-completion help now requests `treehouse.decorate` instead of `home.exit`, matching the visual hint that highlights decorations and the porch pad. Because `AudioManager` is shared code owned by Astra, `treehouse.decorate` is emitted via `LabradorGuide.help_requested` and will automatically play audio once Astra registers `treehouse.decorate` in `AudioManager.VOICE_MANIFEST` and supplies the approved MP3.
- All four buildable parts (`platform`, `ladder`, `window`, `roof`) are wooden treehouse pieces, matching `treehouse.fit` (“miếng gỗ”).
- Mismatches at a wrong socket remain strictly nonverbal (gentle silhouette wiggle + soft wood tap `impact_wood_light_000`) and leave the piece with Mira.
- No substitute voice clips are played while recordings are missing.
