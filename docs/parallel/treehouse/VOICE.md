# Treehouse Voice Manifest & Handoff for Astra

No ElevenLabs synthesis was performed. Labrador waits silently for a deliberate tap or `H` press (zero unsolicited welcomes, idle prompts, retry reminders, or held-key coaching).

| Cue ID | Trigger | Speaker | Exact Vietnamese Text | Local File & Status | Visual Fallback (No Spoilers) | Cancellation Rule |
|---|---|---|---|---|---|---|
| `treehouse.fit` | Deliberate Labrador tap or `H` while fewer than 4 wooden parts (`platform`, `ladder`, `window`, `roof`) are placed | Chú Labrador | “Con mang miếng gỗ đến chỗ có hình giống nó nhé!” | `res://assets/audio/vi/treehouse.fit.mp3` — **MISSING** (registered in `AudioManager.VOICE_MANIFEST`, awaiting Astra/Thuc approval & ElevenLabs batch) | If hands empty: gently pulse all remaining wooden supply pieces. If carrying a wooden piece: gently pulse **all** remaining empty silhouettes equally (never revealing the single matching socket). | Cancelled immediately on successful placement (`AudioManager.cancel_line("treehouse.fit")`), on Home/Esc (`labrador.stop_speech()` / `AudioManager.clear_dialogue_queue()`), or when Mira starts moving if a welcome were ever active. |
| `home.exit` | Deliberate Labrador tap or `H` after all 4 parts are placed | Chú Labrador | “Con chạm vào hình ngôi nhà để chọn trò khác nhé!” | `res://assets/audio/vi/home.exit.mp3` — **MISSING** (shared playground cue awaiting Astra/Thuc approval & ElevenLabs batch) | Gently pulse the reusable decoration stands so Mira knows she can keep decorating or tap Home. | Cancelled immediately on Home/Esc (`labrador.stop_speech()`). |

## Notes for Astra & Thuc
- All four buildable parts (`platform`, `ladder`, `window`, `roof`) are wooden treehouse pieces, so the wood-specific wording in `treehouse.fit` (“miếng gỗ”) matches every buildable piece accurately.
- Mismatches at a wrong socket are strictly nonverbal (gentle silhouette wiggle + soft wood tap `impact_wood_light_000`) and leave the piece with Mira.
- No substitute voice clips are played while `treehouse.fit.mp3` and `home.exit.mp3` are missing.
