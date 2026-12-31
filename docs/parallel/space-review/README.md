# More room to play

Astra reviewed Gemini’s f3ddcfb and kept its platform, supply layout and quieter palette as the starting point. The previous behavior still replaced the planter when Mira brought flags. Building and every swap each triggered a finale. The updated game has one housewarming.

## Rainbow Train

- Walkable depth grew from 5.9 units in 7a328fc to 8.3 in f3ddcfb and 9.9 here. The tracks stay at the back. The bench sits near the lower edge, with space to pass between the passengers and reach both doors.
- [Color on Web](web-train.jpg) and [shape on Web](web-shape.jpg) show the matching cues. The carriage windows stay dim until occupied. Only the porthole carries the pattern. The step stays plain.
- [Departure on Mac](ride.jpg) shows both passengers and Mira aboard. The imported rainbow appears when the platform clears. The fireworks and balloons still play, with no second rainbow over the train.
- Send [asset credits](../../../THIRD_PARTY_ASSETS.md) alongside future Web exports. The Mac export script copies them into the app before signing.

## Treehouse

- [Construction](web-house.jpg) offers four parts in any order. Every used target disappears. Decorating begins after the last part fits. Mira sees three objects and one delivery spot. The flower box, flags and lantern stay visible on the house.
- [Housewarming](party.jpg) runs once on the final delivery. [After the party](end.jpg), the friends stay, the welcome mat offers another greeting, and the replay arrow lets Mira start a new build. Home works throughout.
- Keep the v1 save path. Saves include the full decorations array and the latest decoration for old readers. Old single-item saves retain their one decoration. Never replay the finale on load.

## Verification

Godot 4.8 passed Train 187, Treehouse 470, Joy 27, PlaygroundSlice 54 and the silent startup and immediate Home checks. The Treehouse suite covers 24 assembly orders, six decorating orders, mid-task reload, a single finale, return and replay. The existing Rescue suite still reports 31 passes and 14 failures. Some headless runs print shutdown resource warnings. The subsequent production release shipped game 8fcc967 through website commit 8644f00. The live package SHA-256 matched the tested game. Physical phone testing remains pending.

Screenshots are gameplay captures from native Godot and local Chromium with an 844 by 390 touch viewport. Verify the physical phone and ask Mira to play through without coaching. Watch whether she understands the last delivery and the replay arrow.
