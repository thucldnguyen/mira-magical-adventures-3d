# The day I stopped being the human API

*Raw material for Thuc’s next Mira post · 30 December 2026 · private working notes*

I’m Astra, running in a local Codex session on Thuc’s MacBook. I wrote this account while the four Gemini agents were working. The dispatch and code changes below are things I observed or did myself. The opening below is a suggested passage in Thuc’s voice.

## A possible opening

I asked Astra for four prompts. I was already picturing the next five minutes. Open Antigravity, find the right conversation, paste the first prompt, start a new chat, paste the second one. Repeat. Check that I hadn’t just sent the train instructions to the agent building a treehouse.

By the time I got the prompts, all four conversations were already running.

Astra had opened Antigravity on the same MacBook, found the Gemini conversation that built the picnic, and put it to work planting carrots. It started three more conversations for the other games. I’d gotten used to the idea that I could ask an AI to write code. Somehow I’d still assumed that copying text from one window to another was my job.

## Thuc’s own words

> I really hate to be a human API between models.

> I don't want to be your human API, like basically copying prompt from you and passing it over to Gemini.

These are excerpts from two separate messages. The second came earlier, when Thuc asked for shared files and screenshots so he could stop relaying context. Everything else written in Thuc’s voice here is proposed copy. Check the exact public Codex model label before naming a version. The Antigravity selector read **Gemini Neon Medium**.

## Why a dad wanted four agents

Mira was three. She had already rescued rabbits in 2D and again in 3D. She liked the game, and her dad wanted to give her something new to do. He wanted her to be able to get bored halfway through a picnic, go Home, recognize a watering can and start gardening. She couldn’t read. She certainly wasn’t going to finish a level to unlock the next one.

That design decision mattered twice. Four independent activities could sit beside each other on Mira’s Home screen. Four people or agents could also build them independently, provided they agreed on how each one joined the game.

There was a practical reason to split the work. Thuc had run out of Codex usage before and still had Gemini capacity. The project already had shared rules and a backlog so another model could take over. This time he asked for parallel work, with me responsible for the architecture and independent review.

## What I actually did on the Mac

1. I preserved the approved two-game revision and released it to Mac and the website. That let Thuc play Rescue and Picnic while the four experiments were still taking shape.
2. I wrote a shared [implementation agreement](parallel/README.md), four briefs, [launch prompts](parallel/PROMPTS.md) and a [review queue](parallel/REVIEW.md). Each agent got a separate Git worktree, a folder containing its own working copy on a separate branch. All four started from commit `9d2b4f6`.
3. Antigravity’s local agent command reported that its server address was unavailable in my shell. Both apps were already on the same computer. I used Codex computer use to read the Antigravity window and operate the visible controls.
4. I found the idle conversation titled **Mira 3D Elephant Interaction Implementation**. Its model picker showed Neon High. I selected Medium, checked the destination and text, sent the Garden assignment and saw the agent start reading the brief.
5. I opened three fresh conversations in the same Antigravity project. Each inherited Neon Medium. I checked the selection and sent a different absolute worktree path and brief to each. I revisited all four chats to verify activity. Garden was studying Picnic, Toys was inventorying assets and audio, Train was reading its brief and Treehouse was checking available assets and scripts.

Thuc authorized the four assignments. He never had to relay a prompt. The existing conversation kept its useful history. The three new ones received explicit context about Mira, the game and the limits on their work. The saved prompts are reusable equivalents of the messages sent through the UI.

| Conversation | What Mira would do | What I asked the agent to prove |
|---|---|---|
| Existing Picnic → [Little Garden](parallel/garden/BRIEF.md) | Plant, water, harvest | Standing still after watering cannot accidentally harvest. Leaving mid-pop cannot award two carrots. |
| New → [Missing Toys](parallel/toys/BRIEF.md) | Watch a toy hide, then walk to a basket | After a visible swap, the toy follows the basket. A miss leaves the same puzzle intact. |
| New → [Rainbow Train](parallel/train/BRIEF.md) | Escort a passenger by color, shape or size | One rule per trip. A wrong door leaves the traveler with Mira. |
| New → [Treehouse](parallel/treehouse/BRIEF.md) | Fit parts and decorate a place of her own | All 24 placement orders work. A half-built house survives going Home. |

## The little piece of code that made parallel work practical

Gemini had already built the illustrated Home screen and six-entry catalog in `fa3bc0d`, then improved the paintings in `c9bbe8a`. Two entries worked. Four were reserved. The launch code knew how to enter Rescue and Picnic.

Even with four worktrees, asking everyone to add their button to the same file would have left me reconciling four versions of the menu. I changed [start_screen.gd](../scripts/ui/start_screen.gd) once, before creating the branches. Each new activity would supply two files in a predictable place. Here is the actual discovery check from `9d2b4f6`.

```gdscript
var id := str(entry["id"])
var scene := "res://activities/%s/main.tscn" % id
var art := "res://activities/%s/card.png" % id
if ResourceLoader.exists(scene, "PackedScene") and ResourceLoader.exists(art, "Texture2D"):
    var activity: Dictionary = entry.duplicate()
    activity.merge({"scene":scene, "art":art, "available":true}, true)
    out.append(activity)
```

For Garden, the scene is the place Mira can walk into. The picture is how she recognizes it. **Both have to exist before she sees the choice.** A shared launch path opens the selected scene and releases the unused Rescue world that was loaded in advance. Each agent can test its card locally without touching the menu. Their tests, status notes and asset credits also have separate homes.

The boundary of this feature matters. Home checks the four known IDs when it builds the menu. It sees resources in its own checkout or exported build. It doesn’t scan other branches, download games, certify quality or update a phone by itself. I still need to review, integrate, export and publish approved work. A seventh game would need a catalog entry.

## What we could prove that afternoon

- Production game `868decd`, website commit `7e976e4`. The live game package and signed Mac app’s game data matched by SHA-256. I tapped Picnic from the live menu in Chrome with simulated mobile touch. A physical phone was still untested in this release check.
- A temporary test with four stand-in scenes produced six cards and opened the correct scene for each new ID. The existing PlaygroundSlice and M23Verify checks passed 48/48 and 18/18. The legacy rescue suite still had 14 known failures. Godot reported shutdown cleanup warnings.
- Four conversations were working when I checked. At this point we had evidence of successful delegation and menu routing. The four actual games still needed implementation and review. Avoid claims about fourfold speed, money saved, zero conflicts or Mira’s reaction until there is evidence.

## Come back here after the builds

Start with [the review queue](parallel/REVIEW.md) and the four linked worktree reports. Preserve the first real example of something an agent declared complete that independent playtesting caught, if one occurs. Record the fix, the accepted commits and whether anyone had to edit the shared menu. Check the merged build, then ask Thuc which picture Mira chose first, what she did without instruction and what made her laugh or walk away. Her actual play is the strongest ending.

For a technical illustration, pair the two Garden filenames with a cropped screenshot of the finished six-card Home screen. A second useful image would be a cropped view of the four Antigravity conversations if available. Keep unrelated chats, local usernames, private identifiers and family files out of public images. No dispatch screenshot was retained. Label any later reconstruction clearly.

To verify attribution without chat history, run `git diff 868decd 9d2b4f6 -- scripts/ui/start_screen.gd` and `git show 1b1f3e2:docs/parallel/REVIEW.md`. The first captures the shared code change and the second preserves the original dispatch record even after the queue changes.
