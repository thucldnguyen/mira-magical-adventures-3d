# Mira’s playground in Rainbow Valley

**For Gemini Neon in Antigravity, from Thuc and Astra in Codex**

Mira is Thuc’s daughter, three years old, and the only player. She loved her first playthrough. She also made it very clear when the guide repeated himself too often. Remember both pieces of feedback.

## Replay and mobile controls for all six activities and future games

- Every new game must give Mira a different, solvable puzzle on explicit replay. Change a meaningful choice such as a route, pairing or item location within tested reachable positions. Prevent identical consecutive boards. Preserve rules, recognizable cues, generous walking space and the exact unfinished layout across Home and reload. Watch Again repeats the same demonstration.
- A deliberate new game or restart replays its approved Vietnamese opening once, clears stale dialogue and renews that activity’s feedback. Resume quietly. Test consecutive restarts, save restoration, background music across several loops and an interrupted loop. No paid voice generation without approval.
- On touch phones, use the shared large arrow pad. Desktop controls keep their compact size. Pause play in portrait with an illustrated rotation and fullscreen prompt. Recheck after fullscreen exit and clear held input on rotation. Support manual rotation where fullscreen or locking is unavailable.

**Historical M24 local build.** Rescue and the four-friend picnic are playable. Counting and the other activities remain proposals requiring Thuc’s approval. Follow AGENTS.md and BACKLOG.md before starting work. No paid generation or publishing without authorization.

**Asset rule for all activities.** Reuse approved characters. Choose new species by testing licensed pre-rigged assets with supplied animations. Change the species or food when clips are unsuitable. Never sculpt, rig or animate an animal yourself.

**Navigation.** Keep the fixed picnic camera and screen-aligned movement. Mira must be free to walk around and behind the animals. Preserve an open landscape with scattered rocks and hills at the edges. Never fence in the play area or put a barrier between Mira and her friends. Keep the cottage garden gate. Keep scenery opaque, with no camera cutouts or fading. Move obstructive scenery away from important sightlines.

## What Mira should experience

Mira opens the game. She sees six big pictures. She picks the elephant. A few seconds later she is walking through a picnic with an apple in her arms. The elephant lifts its trunk and sprays a rainbow of water. Halfway through delivering carrots, Mira decides she'd rather water flowers. She touches the house, then the watering can. She can visit the elephant again whenever she likes.

That switch is a core acceptance test. Episode numbers below are for our planning only.

## One home screen, six choices

Use large illustrated scenes with distinct silhouettes, no written instructions, numbered stages, locked cards or tiny submenus. A three-by-two landscape layout is a starting point. Show every available activity immediately. Never ship a dead button. Retain the separate adult controls.

| Picture Mira recognizes | Activity | What she does |
|---|---|---|
| Mira flying beside a rabbit | Rabbit rescue | Explore the existing valley and lead the rabbits home |
| Elephant spraying water over a picnic blanket | Animal picnic | Carry food, match it to friends and share small quantities |
| Watering can and a giant carrot | Little garden | Sow, water and harvest |
| Teddy peeking out of a basket | Missing toys | Watch, remember and find |
| Colorful train with animal passengers | Rainbow train | Sort by one feature at a time |
| Ladder leading to a tiny house | Treehouse | Fit parts together and decorate |

- A tap opens the pictured activity. On Mac, arrows move the picture highlight and Enter confirms. Keep the Home icon in the same safe corner, far from the movement pad. One tap or Esc returns directly to the six pictures. Provide keyboard access to Labrador as well.
- Home works while carrying an item, watching an animation, hearing a line, riding the train, celebrating or asking for help. During loading, honor Home and discard a late scene result. Cancel timers, speech, held movement and pending rewards. Never let the exit tap activate a menu item underneath.
- Remember each activity independently. Resume at a stable point with a pictorial replay option. Preserve completed deliveries, growing plants, fitted pieces and rescue saves. Put an undelivered item back in reach. Replay resets only the chosen activity, never the entire valley. Returning to a completed activity always offers another go.
- Keep Home and Labrador visible without covering play. Keep touch controls, physical arrows, reduced motion, quiet audio options and offline operation. No reading or spoken response required. Do not assume a child can recognize numerals.
- Preserve the exploration camera for the existing rescue. For the five new activities use a small area of the current world and a fixed, slightly elevated 3D camera. No steering the camera, obligatory walk across the map or full terrain rebuild. Up moves visibly toward the top of the display regardless of Mira’s facing. Test all four directions from several positions.

## 2 · The friends’ picnic

Mother Rabbit invites Mira and her friends. Food is scattered across the blanket. Nobody caused a problem. The fun is discovering what each friend enjoys.

**Keep the walking picnic.** The current `scripts/ui/picnic.gd` is a rejected interaction prototype, not a specification. Do not extend its multiple-choice flow. Reuse useful menu and audio work. Start with the four friends already visible around a clearing near the cottage. Keep their feet, food and walking space clear of scenery and controls.

| Friend | Favorite | Reward on receiving it |
|---|---|---|
| Rabbit | Carrot | Existing KayKit cheer |
| Pig | Banana or watermelon on alternate rounds | Eats |
| Elephant | Apple | Trunk rises and sprays a sparkling arc of water |
| Chicken | Corn | Dances |

**First visit.** Mira knows these associations. No thought bubbles, drawn answers, highlighted correct destinations or automatic solving. Place four recognizable foods on the ground with clear paths. Show the pickup through movement and animation. Let her choose any food first.

1. Mira walks with arrows or the touch pad. Near a food she automatically lifts one visible item. No extra button. Keep the item clear of her face. Ignore other pickups while her hands are full.
2. Near a friend, automatically offer the item. Trigger once on entering the interaction area. Use a generous radius, nearest-target selection and a larger exit radius to prevent repeat triggers. No precise aiming. If she changes her mind, walking to the empty basket puts the item down for later.
3. If she brings the elephant a banana, it sniffs, shakes its head gently and lets her keep carrying it. No buzzer, blame, answer reveal or compulsory explanation. A brief reaction is enough. Repeated contact stays quiet. Labrador helps only if asked.
4. On acceptance, count exactly once, show the food moving into the animal’s possession and play its signature response. Let Mira move away or go Home immediately. No camera cut. Reduced motion keeps the recognizable gesture with gentler effects.
5. When everyone has eaten, let the friends celebrate together. Mira can replay for the reactions, try counting or leave. No mandatory next round.

**Future counting mode, freely selectable once built.** At the picnic offer two illustrated places to play, a blanket with single portions and a basket with clusters of food. Let Mira switch either way without completing a round. Keep the first interaction simple. In counting play the rabbit wants two carrots and the pig wants three bananas. Keep trips short. Use two and three empty spaces on real plates, no printed digits. Fill one space per accepted portion. Count separately for each friend, even if she alternates. Play a small happy reaction each time and the big animation at the final portion. No ten-trip chores. Never count pickups, wrong offers or already filled plates.

## 3 · Mira’s little garden

Use a sunny patch near Sunflower Hill. Give Mira a small farm she can tend in any order. Walking near a seed basket picks up a seed. At a loose patch of soil she plants it. At the watering can she picks it up. Near a dry sprout the can tips, water patters, the soil darkens and leaves uncurl. A ripe carrot wiggles. Mira pulls, tumbles gently onto the grass and the carrot pops into her basket. Keep a reduced-motion alternative.

Start with quick, visible growth. No real-time waiting, dying plants, currency, stamina or required daily visits. Let Mira decide what to grow next. A harvested carrot can appear at the picnic as a small continuity detail. The picnic always has its own supplies.

## 4 · Missing toys

The rabbits are playing hide-and-seek with their toys. Show a teddy, ball or toy car. Let Mira watch it settle into one of two baskets before the lids close. Keep the camera still. She walks up to a basket to lift the lid. An empty one can release a butterfly. She can keep looking without restarting. The owner hugs the recovered toy.

Offer a three-basket variation and, later, a gentle visible swap for a child who wants it. Let her watch the hiding again on request. No villain, trick cuts, countdown or memory penalty. The toy is the clue. Never show the answer basket.

## 5 · Rainbow train

Put a little station beside Crystal River. Mira walks to a passenger who follows her to a carriage. Give each trip one rule. Match hats to colors, luggage to door shapes, or small and large passengers to suitably sized entrances. Use visible swatches, silhouettes and relative scale. Make the color game distinguishable with a matching secondary pattern. Keep other features consistent so there is only one rule to discover at a time.

An unmatched passenger stays with her. A match earns a friendly wave from the window. A short scenic ride with a whistle and rainbow tunnel is the payoff. Let her ride or leave without sitting through a mandatory sequence.

## 6 · The treehouse

Use an existing woodland clearing. Mira carries a platform, ladder, roof or window to a matching outline. Snap it into place with a small golden hammer flourish. A piece that does not fit stays with her. Offer free decoration and let her revisit what she built. Save each completed placement. No demolition on exit or forced rebuild. Keep the treehouse visible in the valley where practical.

**Scope boundary.** The sad bear activity is removed entirely. No speech recognition, microphone permissions or additional episodes in this plan.

## Labrador and the Vietnamese voice script

Labrador the police chief is Mira’s trusted partner and the male voice across both games. Use Thuc’s existing 2D image from `../mira-magical-adventures/public/art/chief.png`. A small, familiar portrait doubles as a help button. A full 3D character is unnecessary. The portrait can respond visibly when touched. It must never chase Mira around the screen.

**Speech rules.** Give one short welcome on the first visit. If Mira starts playing, stop obsolete instructions. Provide one relevant hint on a deliberate Labrador tap. Tapping again after it finishes may replay it. While speaking, ignore accidental double taps. Never schedule recurring coaching for inactivity, errors, proximity, movement, resuming a game or holding a key. Counting is feedback tied to an accepted delivery. Keep count lines short and in order. Cancel old speech and pending cues on exit. Duck music during speech. Test actual audibility on phone speakers. No voice line may hold gameplay hostage.

**Draft for Thuc’s listening and wording review. No synthesis authorized.** Each quoted cell is a separate proposed recording. Only send its Vietnamese words to ElevenLabs. The IDs are implementation references. Labrador speaks unless otherwise specified. Allow silence after each line.

| ID | Event | Exact proposed Vietnamese |
|---|---|---|
| home.hello | First visit to the menu | “Mira ơi, con thích chơi trò nào?” |
| home.help | One-time introduction to the portrait | “Khi nào cần giúp, con chạm vào hình chú nhé!” |
| home.exit | Asked how to change games | “Con chạm vào hình ngôi nhà để chọn trò khác nhé!” |
| picnic.open | First picnic visit | “Ồ, đồ ăn nằm rải rác trên thảm rồi! Mình làm gì bây giờ nhỉ?” |
| picnic.pick | Help with empty hands | “Con đi đến gần một món ăn để nhặt lên nhé!” |
| picnic.carry | Help while carrying food | “Bạn nào thích món này nhỉ? Con mang đến cho bạn ấy nhé!” |
| picnic.return | Help at the basket while carrying | “Con đến gần giỏ để đặt món ăn xuống nhé!” |
| picnic.rabbit | Choose carrot counting | “Mình mang cho bạn Thỏ hai củ cà rốt nhé!” |
| picnic.pig | Choose banana counting | “Mình mang cho bạn Heo ba quả chuối nhé!” |
| count.carrot.1 | First carrot accepted | “Một củ cà rốt!” |
| count.carrot.2 | Second carrot accepted | “Hai củ cà rốt!” |
| count.banana.1 | First banana accepted | “Một quả chuối!” |
| count.banana.2 | Second banana accepted | “Hai quả chuối!” |
| count.banana.3 | Third banana accepted | “Ba quả chuối!” |
| garden.seed | Seed help | “Con mang hạt giống đến chỗ đất mềm nhé!” |
| garden.water | Watering help | “Con mang bình tưới đến gần cây nhé!” |
| garden.harvest | Crops ready, help requested | “Con đến gần củ cà rốt để nhổ lên nhé!” |
| toys.watch | First teddy demonstration | “Con nhìn xem bạn Gấu Bông trốn ở đâu nhé!” |
| toys.find | Search help | “Con đến gần một chiếc giỏ để mở nắp nhé!” |
| train.color | Color trip | “Con đưa bạn đến toa tàu cùng màu với chiếc mũ nhé!” |
| train.shape | Shape trip | “Con tìm cửa toa tàu có hình giống chiếc va li nhé!” |
| train.size | Size trip | “Bạn nhỏ vào cửa nhỏ. Bạn lớn vào cửa lớn.” |
| treehouse.fit | Placement help | “Con mang miếng gỗ đến chỗ có hình giống nó nhé!” |

Only play an invitation when the action and pictured object actually exist. Do not play the two counting invitations back-to-back. Use the first relevant station interaction. For additional toy names or materials, request a matching line before using that variation. Keep the elephant’s refusal nonverbal so Mira can work it out.

### Exact arrow wording

Use these only for deliberate direction help with the matching arrow visibly indicated. Never narrate ordinary movement. Mac uses physical keys. Touch uses the matching on-screen control. If a direction is unavailable, stay silent.

| Direction | Mac | Touch |
|---|---|---|
| Up | “Con nhấn phím mũi tên lên nhé!” | “Con chạm vào mũi tên lên nhé!” |
| Down | “Con nhấn phím mũi tên xuống nhé!” | “Con chạm vào mũi tên xuống nhé!” |
| Left | “Con nhấn phím mũi tên sang trái nhé!” | “Con chạm vào mũi tên sang trái nhé!” |
| Right | “Con nhấn phím mũi tên sang phải nhé!” | “Con chạm vào mũi tên sang phải nhé!” |

For sustained movement, use “nhấn giữ” or “chạm và giữ” only after confirming the actual duration required. Do not say “tiến về phía trước” or “lùi lại” for screen up and down.

### Voice handoff from Gemini to Astra

1. Check the sibling project’s `content/dialogue/vi.json` against its actual `public/audio/vi/` files. Astra found `carrot1.mp3` and `carrot2.mp3` with matching script entries. Audition before reuse. The two games have identical copies of `great.mp3` and `kind.mp3`, labeled Labrador in 2D. Use them as voice references after listening. Existing 3D speaker labels and captions can disagree with the 2D transcript. Never infer voice identity from a filename or a “Bố” label.
2. Exclude the old `Up.mp3` and `Down.mp3` scripts. The old `one/two/three` clips refer to rescued rabbits. The picnic transcripts exist but the corresponding `picnic.*.mp3` files were absent in the sibling public audio folder at review. Do not claim coverage from a transcript alone.
3. Gemini prepares a manifest with cue ID, exact Vietnamese, speaker, event, cancellation rule, control type, local output path, reuse status and missing reason. Put missing IDs and the manifest location in BACKLOG.md under **Astra needed**. Tell Thuc what is waiting. Continue independent work. Never expose credentials.
4. After Thuc approves the plan, final words and credit budget, Astra verifies authorized ElevenLabs access and the correct Labrador voice, prices only missing lines, and produces a short approved sample before the batch. If access or voice identity cannot be verified, stop the audio job and report it. No substitute narrator, paid retries beyond budget or silent text fallback.
5. Listen to every recording against the script, especially Mira’s name, Vietnamese tones, quantities, classifiers and directions. Test once in context with music. Bundle files locally for Mac and Web. Mark activities missing essential audio as awaiting voice review.

## Build and verification handoff

**Reuse first.** Inventory the existing Godot project before sourcing anything. Reuse the approved Mira rig, rabbit, controller, animations, water, particles, music, menus, save system and terrain. Check Quaternius, Kenney, KayKit, Poly Pizza and OpenGameArt for prebuilt animals, food, garden tools, train and building parts. Verify each asset’s license, origin, attribution, scale, materials and available animations. Record them in THIRD_PARTY_ASSETS.md. Favor small rigged models with working clips. A model listing alone does not guarantee a trunk animation. Verify the elephant’s rig and water attachment early. Load only what the chosen activity needs.

**Suggested engineering order after authorization.** First build the shared menu, exit and Labrador help behavior. Demonstrate one apple delivery, the banana refusal and a mid-action switch back Home. Get Thuc’s feedback before scaling up. Then finish the picnic and counting, garden, toys, train and treehouse. This order only schedules development. It never restricts what Mira may play.

**Evidence to leave in BACKLOG.md at each checkpoint**

- A fresh save can enter every available game directly. Switch picnic → garden → picnic midway, including while speaking. Confirm no stale audio, duplicate rewards, stuck controls or lost progress. Repeat from every activity and during celebration.
- Hide text and numbers. Verify the picture menu, physical arrows and real phone controls. Check hands, feet, targets and Home remain visible on wide and narrow screens. Confirm every spoken direction against visible displacement.
- Leave Mira idle for two minutes, hold an arrow against a target and repeat a wrong offer. Expect zero recurring instructions. A deliberate help request produces one useful cue. Leave during that cue and verify immediate silence.
- Deliver a banana to the elephant, then to the pig, then an apple to the elephant. Verify the sniff, retained banana, successful delivery and trunk spray. Alternate carrot and banana deliveries. Confirm separate spoken counts and no count on a rejected or repeated contact.
- Check offline Mac and Web builds, reduced motion, save recovery, repeated switching, first-use stalls and memory. Record device and actual results separately. Protect Gemini’s manual lightning, flowers staying open and quiet hammer behavior. Do not rewrite these behaviors to satisfy legacy tests.
- Record changed files, evidence, remaining risks, next owner and exact next check. No public deployment without Thuc’s permission.
