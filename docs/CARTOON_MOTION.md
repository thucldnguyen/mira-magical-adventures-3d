# Mira's cartoon movement

Double-click **Play Mira Cartoon.command** in this checkout. This uses the installed Godot 4.8 and the same game and save as the regular launcher. The regular launcher keeps the base animator. The alternative mode selects a subclass only when started with `-- --cartoon-motion`. No remote service, Blender or cartoon project is needed at play time.

The mode targets the cast T-pose rig exported from the family's Episode 5 studio. Incompatible skeleton names fall back to the base pose code. A GLB without a skin cannot be made to deform by adding clips alone. A new import needs fresh verification.

- Taps and the first 0.45 seconds of walking use Walking_A. Sustained movement switches to Running_A with matched gait phase. This is a visual transition and keeps controller speed, physics and tree assist unchanged.
- Space uses the cartoon's fly and flyFast poses. Reduced motion keeps the gentler hover pose during steering.
- Hammer poses affect the arms, leaving the legs and hips free to continue the current movement. Idle and reunion use the same clip system.
- The cast rig has no cape joints in its main skin. The current cape follows the model. Future work includes cloth motion and aligning the hammer grip during horizontal flight.

## Sources and regeneration

The family's local `Mira_Mino_Studio-e05-3d` folder lists Kay Lousberg's KayKit Adventurers 1.0 as CC0 1.0 in ASSETS.md. This library uses its Idle, Walking_A and Running_A motions through cast/moves.js. The fly, flyFast, hammerUp, hammerHit and cheer poses are from the family's cast/acting.js. Only the sampled motion data is packaged. The bake handles two invalid wrist blend weights in memory. It leaves the cartoon project unchanged.

Rebuild in a private copy with the matching cast proportions and the studio's Node dependencies installed. The temporary motion.json contains local pose samples. Keep it out of the commit.

```sh
node tools/bake_motion.mjs "$HOME/Documents/Fun/Mira_Mino_Studio-e05-3d"
engine=/Applications/Godot.app/Contents/MacOS/Godot
"$engine" --headless --script tools/pack_motion.gd
"$engine" --headless --fixed-fps 60 --quit-after 600 res://scenes/CheckCartoon.tscn -- --cartoon-motion
bash tools/check.sh -- --cartoon-motion
```

Expect six motion passes and 33 gameplay passes. Check the transition from a short tap to a long hold, the silhouette during flight and the hammer contact point in a window. Headless checks cannot establish visual quality.
