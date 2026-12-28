# Automated Acceptance Test Results

- **Passed**: 17
- **Failed**: 0

| Category | Test | Status | Details |
|---|---|---|---|
| Rescue | All 24 combinations (6 orders x 4 groupings) + empty-hand + no duplicates | **PASS** | 24 combos verified |
| Persistence | Reload 1 home + 2 followers | **PASS** |  |
| Persistence | Reload 2 home + 1 RETURNING_HOME | **PASS** |  |
| Persistence | Reload all home without duplicate reunion | **PASS** |  |
| Persistence | Graceful recovery from invalid save | **PASS** |  |
| Persistence | Deliberate reset removes save file | **PASS** |  |
| Movement | Tree Problem: Hold Up squarely against tree -> bump & detour past | **PASS** | final_z=-7.84 detours=1 |
| Movement | Immediate stop on key release | **PASS** | speed=0.000 |
| Flight | Single-press Space takeoff to real altitude | **PASS** | y=3.20 |
| Flight | Steer over Crystal River & trigger water ripples | **PASS** | x=13.30 |
| Lightning | Midair lightning cast while hovering | **PASS** | casts=1 |
| Flight | Safe landing search over water glides to dry bank | **PASS** | landed_x=15.78 |
| Lightning | Transform Forest Puff & unlock White Rabbit | **PASS** |  |
| Lightning | Cleared encounter remains friendly without duplicate transform | **PASS** |  |
| Accessibility | Arrows-only assisted lightning opens Magic Flower | **PASS** |  |
| Polish | At least 12 distinct player-triggered world reactions | **PASS** | 16 triggered: ["grass_rustle", "tree_bump_shake_leaves", "cottage_gate_opens", "fish_dart_away", "flight_water_ripples", "landing_grass_ring", "butterflies_scatter", "lightning_opens_flower", "butterflies_from_flower", "lightning_lights_stone", "mushroom_wobble_chime", "fireflies_scatter", "kick_ball", "roll_apple", "birds_take_off", "bridge_wood_footsteps"] |
| Polish | Reduced motion setting toggles cleanly | **PASS** |  |
