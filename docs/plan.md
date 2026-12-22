# Plan

## State: complete game (0.6.0)

Six dishes from the agar plate to the way out of the lab, each with its own rule, enemy, room,
instruments, challenges and page of mutations. 64 nodes on six pages, five forks that can be
turned for free between runs. Every dish ends with its own celebration, the last one with an
epilogue. Demo builds end at dish 1.

New in 0.6.0: a strong colony has to be led (dozing mat, resistant strains, hazards that keep
pace, thin gel), three challenges per dish and pay for the seconds to spare; a bench of its own
for every dish with instruments that answer the run; mutations shown at work and sealed pages
that can be looked into; a boot screen instead of a frozen window; simple graphics that saves
time; plural forms; an icon and splash that look like the game.

Saves of all earlier versions load. The format is version 2 since 0.6.0 (challenges per dish).

Length measured with bots: 56 runs and 38 minutes inside runs for an active player, 63 and 44
for a novice (`docs/gdd.md`). With the web, the summaries and the celebrations that is an
estimate of about two hours, not measured with people.

Checked by: unit tests for every rule class, seeded bot campaigns as balance test, idle against
active and every fork side on the hardest tier of every dish, scene runner tests of the game
flow, a scripted playtest with real input that also plays the whole campaign to the epilogue,
the same pictures before and after at four sizes, a frame time bench, a frame log of the start.
Numbers are in `docs/testing.md`.

## Known weak points

1. Balance and length are tuned against bots, not people. The catch of a strain and the dozing
   mat are new rules nobody has met without knowing them.
2. Nobody has listened to the sounds with intent yet. Tests prove levels, no clipping and a
   clean loop, not that they are pleasant. There is no composed music.
3. An active bot needs only 14 to 21 seconds for a dish once everything is grown. The run is
   busy now, but short.
4. The forks differ by a second or two for the bot. The shepherd is the better side in one
   dish only.
5. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
6. The phone layout is checked in a window of a phone's shape, not on a phone. Simple graphics
   was measured on a desktop card only.
7. `dish_sim.gd` and `mutation_web.gd` sit close to the 600 line lint limit.
8. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game. The store button says that the page is on its way until
   `GameConfig.STORE_URL` is set.

## Next

1. Human playtest (5 people: first 15 minutes, then the whole game). Watch for: do they find
   pull, cut and burst without reading; do they turn a fork; where do they stop.
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Steam page, real `STORE_URL`, own app id, achievements in Steamworks (`docs/release.md`).
4. Frame time and touch on a real phone.
