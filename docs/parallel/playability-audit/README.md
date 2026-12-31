# Astra’s playability review for Mira

Game cd60db3 and website 615657b. The local Web pack matched the website checkout byte for byte. Chrome phone emulation at 844×390 with touch. No physical phone test. In separate Godot 4.8 Compatibility scenes with saves disabled, I moved Mira to trigger positions and observed the actual physics handlers. This review makes no production changes.

## First priority • protect her intention

[Train](train.jpg) • Started on color, joined the first passenger, then entered the size pad. Color became size and the escort disappeared. See activities/train/main.gd, _check_mode_pedestals and select_rule. The latter clears seated passengers and persists the new state.

[Toys](toys.jpg) • Entered the three-basket pad during a two-basket search. The variant changed and search ended. See activities/toys/toys_activity.gd, _check_variant_pads and select_variant. Toys also handles direct pad taps.

Use one consistent illustrated choices button next to Home, outside the walking surface. On tap or keyboard activation pause play, release movement and show three pictorial options. Highlight the current choice. Consume the opening tap and require a fresh selection. Touching outside, closing or reselecting resumes exactly. Preserve each mode when switching, including boarded passengers and the toy’s exact hiding draw. Keep Watch Again separate. Test every former pad on foot mid-round and with an active held arrow. No state change, including after reload.

## Second priority • show progress and make room for play

[Garden](garden.jpg) • The soaking ring measures cooldown. The game automatically pours again after three seconds while Mira remains beside a dry bed with the can, then requires leaving and re-entering to harvest. Three outlined water drops above each planted bed should fill on actual pours and restore from water_count. Pulse only the next drop during soaking. At three, swap the drops for a gentle harvest cue. Avoid making Mira walk away three times. Move carrot and corn to the lower center flanking an empty spawn lane. Put the can lower right, clear of touch arrows, and keep beds above. Let her walk up to plant and down for supplies. Avoid automatic swaps en route.

[Picnic](picnic.jpg) • The bunny stayed on Idle_A when respond(false) ran. Its six authored clips lack No, so scripts/activities/picnic_guest.gd silently returns. Use an existing licensed refusal clip compatible with the rig or select an animal with one. Keep food in hand. Test wrong then right for every guest, including visible movement. The local Blender generators build and animate the monkey and pig against the asset reuse rule. The runtime pig differs from the credited Quaternius pig. Reconcile before another art pass.

## Visual evidence

[Compatibility original](original.jpg) · [Green fabric study](fabric.jpg) · [Warm study](warm.jpg). The latter two are runtime experiments on the Mac, not shipped changes. The current 5.2 by 2.75 blanket is scaled 1.85 by 0.96 with one texture stretched across it. Grass is vivid while the pig, rabbit, train trim and blanket lose detail. Chrome reported 20 null-material errors between Picnic and Garden captures. Investigate separately from exposure. The same errors occurred on the Mac Compatibility run.

[Grab3D CC0 picnic](https://grab3d.com/models/props/picnic-blanket/) loaded successfully but came as a single mesh with food. Avoid decoy objects. [Poly Haven CC0 Gingham Check](https://polyhaven.com/a/gingham_check) worked on the existing mesh. The warm experiment used 1K diffuse with mipmaps, UV scale (0.85, 0.205), unshaded cream and berry mapped from green, blanket Z scale 1.23 and sun energy 0.43 instead of 0.68. Improve contrast behind the apple and carrot, bring back cloth shading, and check on an actual phone before shipping. No claim of final lighting calibration.

The website checkout already includes the 14 recordings. Do not regenerate. The standalone Mac bundle still has the older 32,062,120-byte pack. Verify signed bundle and browser parity separately.
