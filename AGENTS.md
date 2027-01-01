## Parallel activity exception for games 3–6

Thuc authorized implementation in separate worktrees. For this batch [the assignments](docs/parallel/README.md) override same-checkout, shared backlog editing and shared credits file instructions below. Work only in the assigned worktree. Use docs/parallel/<id>/STATUS.md for checkpoints and CREDITS.md there for provenance. Astra owns integration and production.

# Mira 3D • start here

Mira is Thuc’s daughter and the sole player, age three. Neon is the Gemini model. Keep play offline, Vietnamese, forgiving and accessible by keyboard and touch. Preserve the approved rig and existing recordings. Leave the sibling Phaser project untouched.

## Standing decisions for every agent

- Every new game must give Mira a different, solvable puzzle on explicit replay. Change a meaningful choice such as a route, pairing or item location within tested reachable positions. Prevent identical consecutive boards. Preserve rules, recognizable cues, generous walking space and the exact unfinished layout across Home and reload. Watch Again repeats the same demonstration.
- A deliberate new game or restart replays its approved Vietnamese opening once, clears stale dialogue and renews that activity’s feedback. Resume quietly. Test consecutive restarts, save restoration, background music across several loops and an interrupted loop. No paid voice generation without approval.
- On touch phones, use the shared large arrow pad. Desktop controls keep their compact size. Pause play in portrait with an illustrated rotation and fullscreen prompt. Recheck after fullscreen exit and clear held input on rotation. Support manual rotation where fullscreen or locking is unavailable.

- Maximize usable walking space in every activity. Lay out the playable routes first. Keep decorative rivers, grass margins, rocks and trees at the edges. Give Mira room to turn, pass behind friends and take a real walk from pickup to destination. Check the farthest positions and touch controls at laptop and phone aspect ratios. Never shrink play into a fenced box.
- Give each task a clear wordless ending. Retire used targets, reward progress without covering the next action, and reserve the biggest celebration for the actual finish. In Treehouse, fit four parts and keep all three decorations in any order before the housewarming. Replay is optional and Home is always available.

- Walking must never switch a game or rule. Use the shared illustrated selector, keep Home accessible, release held movement, and preserve each mode independently. Missing Toys shuffle has three baskets and three exchanges. Preserve the two-basket arrows picture and exact Watch Again draw.
- Give every real success a visible, audible consequence. Make milestones feel special with the shared joy signal, layered local effects and playful animation. Avoid duplicate rewards on replay, reload, standing still or restoring a mode. Keep controls usable, Labrador audible and reduced motion meaningful.

Read [Mira’s playground plan](docs/MIRA_PLAYGROUND.md) before changing gameplay, menus or sound. These decisions supersede old milestone notes, tests and prototypes. Thuc approves implementation separately from planning. Never start a new game mode, spend credits or publish from a planning request.

- Mira is three and cannot read. Hide every word and numeral in a child playtest. She must still be able to select, understand, play, leave and revisit each activity. Teach through clear Vietnamese speech, recognizable pictures and visible consequences. Text belongs in optional captions or parent tools. No reading, speech recognition, quizzes or multiple-choice cards required.
- One illustrated activity menu. Every finished activity is open immediately, in any order. One always reachable Home action from every state, even mid-animation, plus Esc on Mac. No progression locks, confirmation reading, timers, penalties or lost durable creations. Keep rescue progress independent. Never restore automatic lightning, closing flowers or repeated hammer prompts to satisfy outdated tests.
- Labrador the police chief is Mira’s favorite character and the male guide in both games. Use the existing 2D portrait, no new 3D model. Verify the actual voice against the 2D reference. Old “Bố” or “Cún” labels are insufficient evidence. Labrador speaks gently once on a meaningful event and otherwise waits. No idle, proximity, retry, held-key or periodic reminders. Let Mira request help by tapping him. Stop stale speech immediately on task change or exit. Mira explicitly disliked repeated coaching.
- Vietnamese voice is essential. Say screen up/down/left/right, never forward/back for the arrows. Verify every cue against actual Mac and touch behavior. Reuse only approved, auditioned clips with the right speaker and meaning. For missing lines use ElevenLabs after Thuc approves the plan, exact script and spend. Without access, record the missing IDs and triggers in BACKLOG.md for Astra (GPT/Codex) and tell Thuc. Never substitute a different voice or ship text-only instructions.
- Keep play blame-free. Nobody caused a mess. Never make the monkey the culprit. Use warm reactions and easy retries. No shame, punishments, forced chores or compulsory long repetitions. The sad bear concept is retired.
- Reuse Rainbow Valley, Mira, animations and licensed assets. Keep a fixed, slightly elevated camera in new activity areas. Preserve the existing exploration camera in rescue. Use direct interaction, generous targets and arrows or touch for the new games. Picnic means Mira walks to collect and deliver food automatically. No answer bubbles or sliding food. Count actual deliveries aloud.
- Keep this file, the plan and BACKLOG.md aligned when Thuc changes a rule. Gemini and Cursor already point here. Keep project memory local and share the same checkout.

## Never reinvent the wheel

- Thuc requires prebuilt animal assets. Reuse approved existing characters first. For a new animal, use an already rigged model with usable authored clips. Never sculpt, rig, pose, keyframe or procedurally animate a replacement animal. Select and play its supplied idle, celebration, eating or gentle response clips. Preserve existing approved characters and their effects. No frightening or violent clips.
- If a suitable model or action is unavailable, change the species and food pairing. Do not force a particular animal. Verify the actual silhouette, clip playback and handoff on this Mac at gameplay scale. Record origin, license, changes and attribution. Prefer downloaded reusable props over re-creating common objects. No placeholders, paid purchases or untested asset recommendations.
- Keep the fixed picnic camera and screen-aligned movement. Mira must be free to walk around and behind the animals. Preserve an open landscape with scattered rocks and hills at the edges. Never fence in the play area or put a barrier between Mira and her friends. Keep the cottage garden gate. Keep scenery opaque, with no camera cutouts or fading. Move obstructive scenery away from important sightlines. Keep demo videos temporary and delete on either verdict.

## Shipping isolated changes

Thuc wants isolated, verified changes to this game shipped as part of implementation without a separate release prompt. Respect any request to hold, plan or review only. Keep unrelated changes out. Push the game to its existing GitHub repo, update only the game's folder in the personal website, and retain the previous revision for rollback. Preserve the website's mobile controls, Vietnamese metadata and analytics when merging the exported loader. Include public asset credits. Verify the live package checksum and launch before reporting success.

## Passing the baton
1. Run `bash tools/handoff.sh` to read BACKLOG.md and inspect this checkout. Run `git status -sb`, `git log -5 --oneline`, `git diff` and `git diff --cached`. Inspect untracked files. The working tree can contain a partial checkpoint after an abrupt credit cutoff.
2. Use this same local checkout across Antigravity, Cursor and Codex. Keep one writer per task and file. Reserve overlapping files in the backlog. On an explicit switch, take over the active item, preserving unfinished edits. If a writer may still be running, coordinate before overlapping changes.
3. Update the Current section **before editing** with task, owner, scope and next check. Keep it current at small milestones. Work the highest open priority. No separate vendor task stores.
4. Run `bash tools/check.sh` and inspect affected gameplay. Record actual results, remaining risks and exact next action in BACKLOG.md. Commit only your changes and the updated handoff together locally. Avoid dependence on chat history, credentials or remote services.
5. On interruption use the last checkpoint plus the diff. Never reset, clean or discard unknown work. Do not publish the private project or spend API credits without authorization.
