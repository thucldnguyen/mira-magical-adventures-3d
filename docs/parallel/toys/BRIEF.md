# Agent 2 · Missing Toys

You are joining Thuc’s local Godot 4.8 project for his daughter Mira, age three. Rescue and Picnic already work. Your ID is toys. Read [the branch contract](../README.md). Mira cannot read. She learns by watching, moving and trying. Her trusted guide Labrador helps only when asked. There is no villain or cleanup task.

## Play promise

The rabbits are playing hide-and-seek. Mira sees a favorite toy travel into a basket and remembers its location. She walks there herself. The toy, basket lids and reward should explain the game even with captions off.

## Build in order

1. Use a sunny cottage grove with a clear strip of floor, one familiar rabbit and two widely separated identical baskets. Place Mira below the demonstration so her head never covers the flight path. Start with a licensed teddy prop if available, otherwise use the existing ball. Rotate in a second recognizable prebuilt toy. No newly modeled animal, including the teddy.
2. Implement show toy → visibly settle into open basket → all lids close together → search → reunite. Keep the toy large long enough to recognize. Preserve basket identity internally, hide every trace of the toy and its shadow, avoid camera cuts or glowing answers. Allow movement while watching. Beginning a search needs a fresh approach, including if Mira waited beside the correct basket.
3. On entering an empty basket’s generous trigger, lift its lid and let a butterfly flutter out once. Leave the empty basket open. Do not move the toy, reset the round or shame her. Finding the toy lifts it into view, then returns it beside the owner. Use the rabbit’s supplied Cheer clip and a heart if no hug clip exists. End with a replayable new hide.
4. Offer two baskets, three baskets and a slow visible swap as selectable physical displays from the start. No unlocking. For the swap, exchange two closed baskets on separated arcs once with no occlusion. The toy travels with its basket. An illustrated replay action repeats the exact same hiding and swap without revealing the answer after closure. Reduced motion offers a slower tracking path or the stationary variant. No timer.
5. Home interrupts every phase safely. Remember the chosen variation. Restore an unfinished round by replaying its demonstration. No compulsory score. Card shows Mira peeking toward a teddy dropping into an open woven basket. Use toys.watch only with a teddy, toys.find only during search. Keep the help action distinct from starting a different round.

## Prove it

Seed tests for each target index and both swap directions. Exercise all misses before success, remaining stationary at closure, replay during the swap, leaving with a lid open, switching variants and returning Home during reunion. Verify a single reward and no target-specific material, glow, sound or shadow. Show the visible hide, closed search and joyful recovery. Check both arrow and touch routes through the actual scene.
