# Six-game release review · 30 December 2026

**Hold the release.** Keep the existing Rescue and Picnic build live. All four branches deliver playable scenes. None delivers its required menu image. Home currently offers exactly two games. No merge, release, agent redispatch or paid speech generation during this review.

## What Mira can open

[Delivered Web Home](mobileweb.jpg) shows two choices. [Diagnostic six-card Home](mobilefixture.jpg) uses the existing Picnic image four more times solely to exercise the launcher. Those repeated images were never part of the submissions. The grid covers Mira’s face even with correctly sized images. Astra owns that layout problem.

Each worker reported image generation capacity errors. Supply distinct, reference-matched paintings in activities/{garden,toys,train,treehouse}/card.png with import metadata. Preserve Home's check for both a scene and a usable picture in scripts/ui/start_screen.gd. For the six-card composition use a quieter landscape or reframe the character outside the grid. Repeat real taps on all six pictures and verify icon legibility at landscape phone size.

## Per-branch findings

| Branch and commit | Assertions passed | Assessment |
|---|---:|---|
| [Garden](mobilegarden.jpg) · 2bf6ba4 | 39 | Hold. One child-facing tap can erase the garden. The seed choices are tiny and the ground under the can washes out on Web. |
| [Missing Toys](mobiletoys.jpg) · 978e487 | 66 | Hold. The initial two-basket game becomes predictable. The three variant selectors look almost identical at phone scale. |
| [Rainbow Train](mobiletrain.jpg) · ea796ca | 135 | Strongest visual teaching. Patterns repeat on the hats and doors. The bright platform loses detail on Web. Enlarge and separate the three mode examples. |
| [Treehouse](mobiletreehouse.jpg) · 7b9987b | 395 | Good placement, persistence and decoration coverage. Four similar pale landing circles and overlapping guide lines make the connections hard to follow. Put a different part silhouette on each pad without revealing the answer. |

### Two fixes to reproduce before sign-off

1. Garden. In activities/garden/main.gd see _refresh_replay_visibility near line 355, replay_garden near 560 and the signal connection near 689. I collected a carrot seed and planted the center bed using the scene's approach triggers in an isolated save. I observed the saved dry carrot and visible Replay, emitted the actual button's pressed signal, then reread the save. All three beds were empty. The same path replaces the basket state. The button is immediately beside Home. Make child replay nondestructive. Keep full reset behind an adult confirmation. Test returning with both ripe crops and a harvest after this exact sequence.
2. Toys. In activities/toys/toys_activity.gd lines 552–561 every repeated draw advances to the other basket. Twelve real start_new_round calls produced 1,0,1,0,1,0,1,0,1,0,1,0 in two-basket mode and the inverse in swap mode. Three-basket draws are also biased toward the next index. Allow independent draws, including repeats. Preserve the exact hide for Watch Again. Add a deterministic repeat-draw test. Test the toy and location independently so the ball or car cannot predict the side.

### Spoken guidance

The new activity help recordings and home.exit are absent from the delivered audio directory. Reuse existing audio only when it says exactly the right thing. Review the four VOICE.md files before buying anything. Prioritize what to do with a seed, how to water and harvest, how to search a basket, each train sorting rule and how to fit a part. One crop-neutral harvest line can cover corn and carrot. Skip teddy-specific narration for the ball and car. Confirm whether any exit recording is needed. In train/main.gd around 722 and treehouse/treehouse_activity.gd around 452, completion currently requests home.exit while the visual hint points at the bell or decorations. Align those actions before enabling speech. Help should remain on demand.

## Verification limits and next gate

I combined the committed activity and test directories from the four branches with coordinator dd0d82b in a disposable project with its own user data. The branches committed only their own paths. I inspected the agents’ start, action and payoff images and rendered my own views. Four headless suites passed 635 assertions in total. Existing PicnicFriends 29, PlaygroundSlice 48, M23Verify 18 and PlayChecks 17 also passed. The legacy rescue suite still had the same 31 passes and 14 failures as the earlier baseline. Some Godot exits still report objects or resources in use.

Godot 4.8 produced a signed local Mac bundle and Web export. The unmodified activity set produced two Home cards in Godot and Chrome. The separate test copy with temporary art produced six. I opened each new activity in that copy via Home and returned, including simulated touch in Chrome at 844 × 390. The four activity screenshots above come from that Web test. This verifies routing and initial display. It does not establish complete touch play on a physical phone, performance parity, or whether Mira can identify the right picture unaided.

After fixes, rerun tests/<id>/run.tscn using Godot --headless --fixed-fps 60, then repeat the combined test with actual illustrations, approved guidance, fresh and resumed saves, Home mid-action, Mac and a physical phone. Keep the two-game rollback until sign-off.
