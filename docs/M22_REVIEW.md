# Astra’s review of Gemini’s first picnic build

Reviewed commit `fa3bc0d` on Thuc’s Mac. This is the requested elephant preview. The menu offers rescue and picnic. The monkey, rabbit and panda deliveries, counting, garden, toys, train and treehouse are still pending. Keep the wordless menu, friendly refusal, quiet idle behavior and one-action exit. Resolve the following before presenting this as a complete picnic.

## What Mira sees

Open the [menu](../build/m22_01_activity_menu.png), [picnic](../build/m22_02_picnic_start.png), [refusal](../build/m22_03_banana_refusal.png), [rescue](../build/m22_04_rescue_home_labrador.png) and [spray](../build/m22_06_spray.png) on the review Mac. Captures are in the ignored build folder.

1. **Give the pictures the quality of the world behind them.** The two outlined SVG cards cover Mira’s face. The doll on the rescue card lacks her recognizable pigtails, red suit and purple cape. Use carefully framed close-ups of the approved in-game assets, without HUD. For rescue, show Mira flying next to a rabbit. For picnic, show the elephant’s expression, lifted trunk and a red apple. Match light direction, crop and rounded frames. Keep the gold selection outline. Place the two choices below a visible face or use a quiet meadow backdrop for the six-card layout. Check both cards at actual phone size.
2. **Keep the banana recognizable.** The Blender model looks like yellow beads. Its full idle spin periodically points it at the camera, hiding its curve. Use a continuous tapered crescent with a dark stem. Keep its broad side visible with a slight rocking motion. The apple needs a stem and a top indentation. Verify both across the entire idle animation.
3. **Show what the basket does.** The empty basket resembles a bowl. Raise its handle above the rim. Show a carried item settling into it before returning to the blanket. Currently the object pops back to its original place. After a refusal, leave the basket available without revealing the correct fruit. When a child asks for help, make the basket respond once in sync with Labrador.
4. **Keep the elephant’s eyes and trunk visible.** Approaching head-on hides the food behind Mira and masks the sniff. Stage the response a little to the side. The spray currently reads as a rigid flat rainbow and large pastel balls hovering above it. Start a narrow stream at the animated trunk tip, taper it into smaller droplets, land it with a little splash, and reveal the rainbow through the mist. Keep the elephant’s happy reaction. Avoid a camera cut.
5. **Clear the rescue opening.** The foreground tree forks around Mira at spawn. Adjust that one tree or fade the occluder. A successful screen-bounds check can still leave a branch in front of her.

The menu art and most new picnic props are custom SVG and procedural Blender work, as documented in THIRD_PARTY_ASSETS.md. Before building more models, compare prebuilt licensed assets against these captures. Preserve the current elephant’s functional animation points if replacing the mesh.

## A small voice budget

The only immediate gap I would spend credits on is getting unstuck after a refusal. With one animal, the retained banana has no recipient. The basket is the only way to free Mira’s hands within the activity. The existing 2D Labrador transcripts do not contain a matching instruction.

| Cue | Decision |
|---|---|
| picnic.return | First priority. Existing script “Con đến gần giỏ để đặt món ăn xuống nhé!” Use the established Labrador voice once on deliberate help after refusal. No automatic playback. |
| picnic.pick | Hold. Watch whether Mira discovers automatic pickup. If she needs help here, this is next. |
| picnic.carry | Hold. The current question implies that a friend here likes the banana. No monkey is present. |
| home.exit | Hold. First test the house icon with Mira. |
| home.hello | Skip. The greeting on portrait press gives no actionable help. |
| home.help | Skip. No active trigger found for this ID. |
| picnic.open | Skip. The scattered food is visible and the line gives no pickup instruction. |

Do not batch the manifest. These seven drafts total 321 characters. The basket line has 40. Characters are not a verified invoice. Recheck the basket line if the interaction changes. Keep the other cues pending review. Avoid a pretend speaking animation or music duck for a chime. For unvoiced requests, offer a one-time visual demonstration of the action without revealing the answer. Test the real help flow before release.

## What the tests established

- The rendered Godot Mac run passed all 42 demo assertions, with extra audio probes and a later spray frame. The process reported four leaked ObjectDB instances at exit. Investigate separately before attributing these to gameplay.
- A separate headless test injected the four arrow key events and confirmed the projected screen direction. Two simulated minutes idle produced zero new dialogue requests. Gemini’s original idle test covers only 30 physics frames.
- Simulated touch on Labrador requested `picnic.pick`. At both pickup help and refusal help the voice player was stopped. The fallback sets `is_speaking` during a chime. For required speech test that the expected MP3 exists, actually starts and stops on Home. The current assertion can pass with missing audio.
- In rescue, `_get_rescue_help_cue()` routes Labrador taps to Mother Rabbit or Mira during normal play. Review that speaker mismatch before paying for any additional narration.
- The old dry-run utility `tools/generate_missing_voices.py` fails with `KeyError: target_file`. Gemini’s manifest uses `local_output_path` and `exact_vi`. Update the read-only checker before using the manifest. Never interpret a missing file as permission to buy it.
- The legacy rescue suite returned 31 passes and the same 14 failures as the pre-demo baseline. Keep the manual lightning and permanent flowers. Distinguish outdated expectations from live defects before claiming the suite is green.
- Real phone play, a Web build, persistence across app relaunch and a child playtest were not verified in this review. The automated demo disables save writes. Verify these separately.

## Progress risk to fix before release

I saved one home rabbit and a fed elephant to an isolated file under build, cleared both in memory, and restored both successfully. I also exercised Home cleanup while temporary rescue replay was active. The replay flag stayed on. In `scripts/main.gd`, the rescue parent button **Chơi lại** switches on `SaveManager.replay`. In `scripts/autoload/save_manager.gd`, this skips normal loads and returns success for ordinary saves without writing them. The flag currently follows Mira into the picnic. That can lose new picnic progress after quitting.

End temporary rescue replay on returning Home and restore the durable rescue state before saving another activity. Test with an isolated save. Start from a saved rabbit, play a temporary rescue, go Home, feed the elephant, quit and relaunch. Both the original rescue and the new picnic delivery must survive. Avoid writing temporary rescue state over the original.
