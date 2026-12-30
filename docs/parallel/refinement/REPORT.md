# Round two • Astra’s combined check

[Six choices](menu.jpg) · [Garden](garden.jpg) · [Toys](toys.jpg) · [Train](train.jpg) · [Treehouse](treehouse.jpg)

Resumed each [recorded Neon Medium conversation](../REVIEW.md) in Antigravity. No replacement sessions. Combined in integration/six-refine. Shared Home and Vietnamese integration by Astra.

| Agent | Revision | Passed | What changed |
|---|---|---:|---|
| Garden | 8732ff8 | 51 | Removed destructive child replay. Adult confirmation required. Checked ripe corn and carrot, preserved harvest and re-entry. Enlarged separate seed displays. |
| Missing Toys | 3d41cc4 | 101 | Independent draws with repeats. Watch Again preserves toy, location and swap. Bigger mode illustrations. |
| Train | a71cc9d | 140 | Wood texture visible on Web, larger rule examples. Tested wrong then correct boarding and matching bell help. |
| Treehouse | 4461174 | 416 | Distinct part silhouettes. Less clutter. Completed house points to decorations or porch. |

Native Godot 4.8 on Mac, isolated QA saves. Visually checked the menu at 1280×720, 900×720 and 844×390. Entered and exited each new scene. In a local Web release in Chrome with simulated 844×390 touch, tapped all six pictures and returned via the Home icon after each. Reviewed each scene and return screenshot. The Web package grew from 32,062,120 to 33,770,416 bytes. Visual differences remain between renderers, especially saturated grass and bright sand on Web.

PlaygroundSlice 54/54 including distinct accessible picture buttons. M23Verify 18/18, PicnicFriends 29/29 and PlayChecks 17/17. Rescue baseline 31 passes and 14 failures, identical failure lines to build/m22-rescue.log. The older tests assume automatic lightning and resulting rescues. Resolve those expectations separately. Some headless runs report resource leaks on shutdown. A preliminary Mac run reported Vulkan pipeline cache write warnings. The final Mac loop did not reproduce those warnings.

## Before release

- [Voice script](VOICE.md) supersedes the individual proposals. No spending or substitute recordings. Confirm cost and script, audition Labrador against the 2D reference, check speech timing and repeat the suites with the final recordings.
- Verify on a physical phone and check signed Mac packaging and performance. No production changes.

The four suites also passed with three-second silent MP3 fixtures in isolated QA only. A separate in-memory check covered one automatic offer, movement, suppression on repeat, on-demand help, double-tap rejection and cancellation on exit. These checks do not establish speech quality or final timing. No fixture belongs in the game.
