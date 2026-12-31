# Round three • Astra’s combined review

I resumed the four saved conversations listed in [REVIEW.md](../REVIEW.md) against cd60db3. Their changes were integrated locally. The website was left alone.

| Activity | Agent revision | Checks | Combined result |
|---|---|---:|---|
| Garden | 3dfa190 | 70 | [Three visible drops](drops.jpg), lower seed stations, butterfly visits and [first harvest](harvest.jpg). A dedicated 3D show runs every tenth harvest. |
| Toys | d80e0ef | 101 | Ball catch and car victory lap. Astra then added [three baskets](web-first.jpg) and [three exchanges](mix4.jpg), including a third-slot save test, replay and reduced motion. |
| Train | c1791b1 | 183 | [Mira rides along](aboard.jpg), with saved passenger progress and escort per rule. |
| Treehouse | 092fb9f | 439 | [Completion](built.jpg) and [doorstep visits](visit.jpg) with a rotating guest and window colours. |
| Picnic | Astra | 32 | [Web cloth and lighting](web-picnic.jpg), borrowed head refusal track, [shared celebration](feast.jpg). |
| Combined | Astra | 116 | Joy 27, PlaygroundSlice 54, M23Verify 18, PlayChecks 17. |

941 passing checks across the nine suites during integration. The separate legacy Rescue acceptance suite was outside this round. Its last known failures are recorded in the earlier review. Some headless tests still log resource warnings at process shutdown. Mac renderer tests occasionally logged Vulkan cache write warnings. A mid-ride teardown warning led to a guard against restoring a detached node. The earlier Picnic null material spam did not recur in the combined browser run.

## Controls and saves

Tap the four tiles beside Home in [Train](train_menu.jpg) or [Missing Toys](web-choice.jpg). On keyboard, M or Tab opens the selector, Left and Right choose, Enter confirms and Escape cancels. The game pauses. Tap outside or pick the current picture to resume. Neither walking nor touching a former pedestal switches anything. Home remains available.

New and legacy single-mode toy saves open the shuffle. Legacy draws remain under their own pictures. After that the last chosen activity is remembered. The two static versions stay available. The illustration with two baskets and arrows was kept by request. The game itself has three baskets and three swaps, each pair moves once. Watch Again repeats the same sequence. No spoken hints about the location.

## Verification

Tested with Godot 4.8, a Mac Vulkan window, isolated QA saves, and local Chrome WebGL with emulated 844×390 phone taps. Reviewed selector, cancellation, returning to Home, warm fabric and colour. Measured the SFX bus during scripted success actions in each game. Observed nonzero peaks in all five. The signed local app and Web export have identical game packs. No physical phone test or production deployment. No new voices or paid services.
