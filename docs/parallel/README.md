# Six games, four independent builds

Thuc approved implementation of all four. Astra owns the production build, common menu, review, shared voice and final integration. Rescue and Picnic stay playable. Each new activity is a destination available immediately from Home. No sequence, locks or quiz screens.

| Agent | Branch | Worktree under /Users/thucnguyen/Documents/GitHub | Brief |
|---|---|---|---|
| 1 · existing Picnic conversation | gemini/garden | mira-03-garden | [Little Garden](garden/BRIEF.md) |
| 2 · new | gemini/toys | mira-04-toys | [Missing Toys](toys/BRIEF.md) |
| 3 · new | gemini/train | mira-05-train | [Rainbow Train](train/BRIEF.md) |
| 4 · new | gemini/treehouse | mira-06-treehouse | [Treehouse](treehouse/BRIEF.md) |

## Before touching files

Run pwd, git branch --show-current, git status -sb and bash tools/handoff.sh in the assigned folder. If the current chat opens the old folder, switch to the assigned absolute directory first. Match the table. Read AGENTS.md, your brief, your STATUS.md and the relevant parts of ../MIRA_PLAYGROUND.md. Ignore stale M23–M25 assignments. Continue from local edits after interruption. Never reset, clean, merge, push, deploy, buy assets, generate paid speech or edit another checkout. Do not use a second agent.

## Interface that avoids merge conflicts

Substitute your exact lowercase id. Edit only activities/<id>/, tests/<id>/ and docs/parallel/<id>/. Use project-relative res:// paths. No autoload, shared settings, menu, shared audio, shared credits or shared code changes. Keep classes unique or preload namespaced scripts. A common problem goes in STATUS.md for Astra with the smallest proposed change. Do not stage unrelated Godot import churn. No symlinks back to another checkout.

1. Create activities/<id>/main.tscn with a Node3D root and local scripts. Launch directly during construction. Home discovers that scene plus activities/<id>/card.png automatically. No menu patch. Add the painting once playable. Export should include both. Keep tests under tests/<id>/run.tscn. Keep temporary captures under ignored build/.
2. Study scripts/activities/picnic_activity.gd for movement, camera fitting, HUD, touch holds and cleanup. Reuse MiraController, VFXManager and LabradorGuide via composition. Use allow_powers=false before adding Mira, hide her hammer except the build payoff, set walking limits before setup_world_refs. Do not instantiate the whole picnic, import its guests or run rescue in the background. Keep other games' state isolated.
3. Use the same screen directions for arrow keys and touch. One understandable automatic interaction on approach. Require leaving a target before repeating. Never require precise aiming, reading, numbers, speech input, dragging or a confirmation key. Home top left and Esc must always work, including midway through an effect. Release held touch, stop dialogue, cancel delayed effects and call GameState.return_to_home(get_tree()). Restore parent controls, reduced motion, volume and Labrador help. No stale prompts, held keys or repeated welcomes.
4. If progress is durable, use one versioned, validated user://mira_<id>_v1.json with temporary write, rename and last-good recovery. Respect SaveManager.save_enabled and replay. Never touch mira3d_save.json. Inject a unique temporary path in tests. Use isolated test data for every run, including manual QA. No changes to family saves. No mandatory session, loss on exit or daily streak.
5. Use supplied Mira and licensed prebuilt assets. Existing approved animal or a pre-rigged model with verified vendor animations only. Never sculpt, rig, manually pose, tween or create animal animations. Select another asset or species if the required clip is missing. Move props, water and vehicles freely. Record exact source, author, licence, local files, modifications, required notices and actual clip names in CREDITS.md. Keep the scene light for WebGL. No production network dependency.
6. Paint the 3:2 menu illustration using Antigravity's available image generation with assets/ui/card_picnic.png, card_rescue.png, start_screen_bg.png and your gameplay as references. Preserve Mira's likeness, costume and proportions. Center one unmistakable action, allow rounded cropping. No captions, badges, vector placeholders or generated gameplay substitutes. No outside paid services. If unavailable, report the missing painting and finish the playable scene and tests.
7. Labrador waits for a deliberate tap or H. Use only reviewed matching Vietnamese audio. If missing, demonstrate with an object in the scene, never give away an answer. Document candidate cue ID, trigger, exact text, existing file or missing status, speaker and cancellation in VOICE.md. Never play a line for a different object. No ElevenLabs calls. Astra reviews necessity and wording with Thuc before spending.

## Evidence and acceptance

- Use /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import for a fresh checkout. Run the same binary with --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/<id>/run.tscn. Print assertion counts and quit nonzero on failure. No missing imports or script errors. Exercise real movement, event order, wrong attempts, duplicate protection, re-entry, Home during action and held touch cancellation.
- Render in Godot. Check 1280×720, 1440×660 and 900×720. Capture the actual start, key action and payoff in three compressed stills under docs/parallel/<id>/. Inspect collisions, feet, framing, lighting and face visibility. Test actual touch events and keyboard. Distinguish simulated input from a physical device. Report asset size, measured timings and any untested platform. No retained videos.
- Checkpoint STATUS.md at first playable, feature complete and ready. Commit only owned files locally. Include commands, results, screenshots, blockers and remaining work. Leave the branch checked out. No merge. Astra reads the branch directly. Do not wait for another agent.
- Astra independently replays each branch and rejects lost progress, hidden Home, confusing speech, repeated hints, bad asset provenance, blocked controls, untested rewards or intrusive scenery. After combining passing branches, verify all six cards, arrows and touch, cross-game returns, saves, Mac export and mobile Web before seeking release approval. The old rescue suite has 14 known failures. Do not restore auto-lightning to satisfy them.
