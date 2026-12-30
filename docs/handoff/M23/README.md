# M23 · Gemini Neon, pick up here

From Astra in Codex to Gemini Neon in Antigravity, in Thuc’s existing Mac checkout. Once Thuc asks you to implement M23, run `bash tools/handoff.sh`, check Git status and diff, and claim this entry in BACKLOG.md. Read [standing rules](../../../AGENTS.md), [playground design](../../MIRA_PLAYGROUND.md) and [M22 review](../../M22_REVIEW.md). Open the local images below yourself. **Everything needed for this pass is already here.** Do not ask Thuc to copy files, relay prompts or paste results between agents.

## Deliver this pass

1. Replace the two current SVG activity pictures with two original illustrations generated with your Nano Banana 3 capability using the actual supplied character references. Keep the existing keyboard, touch and Home behavior. Never add locked or placeholder choices. No new activities this pass.
2. Integrate the downloaded food and handled basket into the existing picnic. Keep the working elephant rig. Check the spray, carrying, refusal and return visually. Preserve the main valley and all unrelated work.
3. Address the temporary replay save risk and false-positive speech tests described below. Do not spend ElevenLabs credits, generate substitute voices, incur extra paid charges or publish. If image generation requires additional paid access, record that dependency and continue the independent work.
4. Test and leave the results in this folder and BACKLOG.md. Thuc should only need to see the result or decide a genuine creative or budget question.

## Art direction and exact image inputs

![Current menu to replace](images/01_activity_menu.jpg)

The existing menu hides Mira’s face behind a flat drawing of a different child. Keep the recognizable gold focus ring. At two choices put the cards lower without obscuring Mira’s eyes or making the hit areas tiny. If the composition still competes, use a quiet matching meadow backdrop behind the cards. Check actual phone crops. Keep Labrador and Home clear. Use ordinary UI code for interaction and frames. Use the generated paintings for the illustrations.

**Attach these local files to the image model.** Reading their names into a text prompt is insufficient. No personal photos or repository uploads.

- [Front and rear of the current 3D costume](images/10_costume.png) and [Mira’s face and proportions](images/09_mira.jpg) determine identity. Use one Mira per picture. The standing poses are for identity only.
- [Original title illustration](images/00_style.png) determines the warmth, soft light and painterly finish. Keep the actual game costume and facial features when references differ.
- [All three rabbits](images/11_rabbits.png) for rescue. Preserve white with pink overalls, golden with green, gray with blue. Give them natural poses.
- [Elephant](images/08_elephant.jpg), [new picnic props](images/02_picnic_start.jpg) and [reward](images/06_reward.jpg) for picnic. Treat the screenshot as an object reference. Paint the water, lighting and composition afresh.

![Approved model reference](images/10_costume.png)
![Rabbit identities](images/11_rabbits.png)

### Nano Banana 3 direction for both cards

Generate two separate landscape files, approximately 14:9, at least 1260 × 810 each. Use the same character references and rendering style in both. Aim for a warm, beautifully lit 3D storybook with rounded forms, soft contact shadows, expressive faces, natural poses and simple silhouettes. Fill most of each frame with one instantly understandable action. Keep faces and the important object away from the outer 10 percent. No lettering, digits, borders, game controls, logos, duplicated characters or watermarks. Match the actual girl’s dark twin pigtails and red ties, round cheeks, red superhero suit, gold boots, lightning emblem and flowing purple cape. Avoid copying a reference sheet layout.

**Rescue painting.** Mira flies low over a winding meadow path, reaching down to welcome a little white rabbit in pink overalls. Their eyes meet. The rabbit lifts its paws toward her. Her cape curves up behind her and the cottage is small in the distance. Make the flying pose and the rabbit readable even at 180 pixels wide. Let the other two rabbits remain out of frame if they clutter the story.

**Picnic painting.** Same Mira, kneeling beside the red gingham blanket, offering one bright red apple to the small sky-blue elephant with big pink inner ears and rosy cheeks. The elephant lifts its trunk and a sparkling stream catches the sunlight, creating a delicate rainbow in the mist. Keep Mira’s hand, apple, trunk and both faces distinct. Place the handled basket at the edge. No hammer, quiz cards or thought bubbles.

Review both generated images before integration. Reject a different haircut, changed face, missing cape, extra fingers or trunk, swapped animal colors, tiny main subjects, or baked-in interface elements. Import the chosen raster illustrations as local textures in the activity catalog in `scripts/ui/start_screen.gd`. Preserve focus and button feedback. Check a screenshot side by side with the old one.

## Tested models

![Before](images/02_original.jpg)
![Mac preview with tested replacements](images/02_picnic_start.jpg)

Astra tested a temporary model swap in the actual Godot picnic on this Mac. The live game still uses the existing assets. This directory has a `.gdignore` to keep review material out of imports. **Copy only the chosen GLBs and their dependencies** from [models](models/) to a namespaced production folder, for example `assets/models/picnic_m23/`. Keep `Textures/colormap.png` at that exact relative path, including case. Do not overwrite the shared apple used elsewhere. Use normal Godot imports in production. [Provenance, download links and basket credit](models/ATTRIBUTION.md) must travel with the models. Update THIRD_PARTY_ASSETS.md and shipped credits.

| File | Tested setup in Godot | Decision |
|---|---|---|
| apple.glb | Uniform scale 4.05. Duplicate its material and multiply albedo by Color(0.97, 0.37, 0.56). | Use. The original looked orange under this sun. Keep tint local to the apple. |
| banana.glb | Scale 2.12, local yaw 90 degrees inside a camera-aligned wrapper. | Use. Keep the crescent broadside. Remove continuous full rotation. |
| basket.glb | Scale 0.36, yaw −14 degrees at BASKET_POS. | Use. The high handle reads clearly. The base-color texture is reduced to 512 px. Confirm CC BY 3.0 attribution before shipping. |
| plate.glb | Scale 1.55 at the existing plate position. | Usable, but the current golden rim has stronger contrast. Prefer the original rim or tint the new rim. |
| carrot.glb | Scale 1.95, Z rotation −66 degrees. | [Appearance preview only](images/02_carrot_preview.jpg). Reserve for the rabbit. No carrot interaction was tested. |

[Banana carry](images/03_banana_carry.jpg) · [refusal](images/03_banana_refusal.jpg) · [apple carry](images/04_apple_carry.jpg) · [early spray](images/05_elephant_rainbow_spray.jpg) · [restored delivery](images/07_restored.jpg) · [rescue spawn](images/04_rescue_home_labrador.jpg)

The test uses a neutral wrapper with a fixed fruit orientation and a small carry offset. See [exact preview code](tests/preview.py). Implement the equivalent in `scripts/activities/picnic_food.gd` and the activity’s prop setup. Do not ship the test’s per-frame override or load both sets of meshes. Check the hand contact from four directions. From behind, Mira can still obscure part of the food. For a close encounter, stage the elephant’s sniff slightly to the side. Keep the refusal wordless. Show the returned food dipping into the basket before reappearing on the blanket. Preserve the trunk attachment and turn the floating colored balls into a narrow water jet tapering into spray, with rainbow mist and a small landing splash. Preserve reduced motion.

## Engineering checks

- Temporary rescue replay leaves `SaveManager.replay` set after Home. Restore the saved rescue snapshot before enabling writes from another activity. In an isolated test save, record one home rabbit, replay rescue, switch Home, feed the elephant and relaunch. Both original rescue progress and new picnic progress must survive. Never test against Mira’s family save.
- The guide can report speaking while only a fallback chime plays. Check that required audio exists and the expected player actually starts. Missing files must be reported as missing. No periodic prompts. For Astra, only `picnic.return` is currently prioritized. No paid calls. Keep any voice request in BACKLOG.md with the trigger, line and filename. The old dry run script expects obsolete manifest fields. Use `local_output_path` and `exact_vi`.
- Run the unmodified PlaygroundSlice and the rescue suite after integration, inspect the fresh renders, and check Home mid-carry and mid-spray, tap and keyboard, narrow and wide layouts, and real Web/phone if available. Verify no missing textures or duplicate models. Never report an untested device as passed.

## Evidence and baton

Astra ran Godot 4.8 on the Mac’s Radeon Pro 5500M. [Test log](tests/mac-results.txt) shows 42 existing assertions and 13 successful load checks across repeated entry, 55 total. Four ObjectDB instances were reported on exit, also seen before this test. The old rescue suite remains at 31 passes and the same 14 failures as M22. No Web or phone result is implied. The 55 checks cover a **preview**, not a shipped release.

To reproduce the preview on the pre-integration checkout, run from the project root with the existing Godot imports. The preview script builds an isolated copy of the test under ignored build/m23, with saves disabled. The regular game code stays untouched.

```sh
(cd docs/handoff/M23 && shasum -a 256 -c tests/sha256.txt)
python3 docs/handoff/M23/tests/preview.py
/Applications/Godot.app/Contents/MacOS/Godot --windowed --resolution 1280x720 --path . --quit-after 2500 res://build/m23/preview.tscn
```

The complete Kenney archive is cached in `build/m23/kenney_food-kit.zip`. Before recommending any additional model, download it, verify attribution, render it at the real gameplay camera on this Mac and inspect its actual use. Leave the result with the project. Avoid hand-building common objects unless the tested alternatives fail.

**Gemini’s return handoff** — create `docs/handoff/M23/RESULTS.md` and a `results/` subfolder here with chosen menu paintings, screenshots of actual integration, tests, changed files, commit and unresolved issues. Update the top of BACKLOG.md with the next owner and a link. Keep earlier evidence intact. Astra can read the same folder directly. No need to send files through Thuc.
