# Plan

## State: complete game (0.7.0)

Six dishes from the agar plate to the way out of the lab, each with its own rule, enemy, room,
instruments, challenges and page of mutations. 64 nodes on six pages, five forks that can be
turned for free between runs. Every dish ends with its own celebration, the last one with an
epilogue. Demo builds end at dish 1.

New in 0.7.0: the last stand, in which a dish that is as good as taken fights back; the machines of
the lab work in shifts, one at a time and announced; forks whose sides look and play differently;
a clear order of what the eye sees first; news in the panel instead of over the dish; no long
frame at a scene cut that is not behind the fade.

New in 0.6.0: a strong colony has to be led (dozing mat, resistant strains, hazards that keep
pace, thin gel), three challenges per dish and pay for the seconds to spare; a bench of its own
for every dish with instruments that answer the run; mutations shown at work and sealed pages
that can be looked into; a boot screen instead of a frozen window; simple graphics that saves
time; plural forms; an icon and splash that look like the game.

Saves of all earlier versions load. The format is version 3 since 0.7.0 (practice per dish: a
colony from before keeps how used it was to the gel of the lab).

Length measured with bots: 49 runs and 34 minutes inside runs for an active player, 66 and 46
for a novice (`docs/gdd.md`). With the web, the summaries and the celebrations that is an
estimate of about two hours, not measured with people.

Checked by: unit tests for every rule class, seeded bot campaigns as balance test, idle against
active and every fork side on the hardest tier of every dish, scene runner tests of the game
flow, a scripted playtest with real input that also plays the whole campaign to the epilogue,
the same pictures before and after at four sizes, a frame time bench, a frame log of the start.
Numbers are in `docs/testing.md`.

## Known weak points

1. Balance and length are tuned against bots, not people. The catch of a strain, the dozing
   mat and the last stand are rules nobody has met without knowing them.
2. Nobody has listened to the sounds with intent yet. Tests prove levels, no clipping and a
   clean loop, not that they are pleasant. There is no composed music.
3. The last stand is the same shape on every dish: hold until the ring is closed. A bot that
   leads its colony never drops below 86 percent in it, so for a good player it is a
   celebration under pressure more than a fight. A novice loses up to half of them.
4. The bot is still only a second or two faster with one side of a fork. The sides look and
   play differently, but nobody has asked people whether they feel it.
5. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
6. The phone layout is checked in a window of a phone's shape, not on a phone. Simple graphics
   was measured on a desktop card only.
7. The summary covers the eaten dish, and the instruments on the benches are flat drawings next
   to the lit colony.
8. `dish_sim.gd` and `mutation_web.gd` sit close to the 600 line lint limit.
9. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game. The store button says that the page is on its way until
   `GameConfig.STORE_URL` is set.

## Next

1. Human playtest (5 people: first 15 minutes, then the whole game). Watch for: do they find
   pull, cut and burst without reading; do they turn a fork; where do they stop.
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Steam page, real `STORE_URL`, own app id, achievements in Steamworks (`docs/release.md`).
4. Frame time and touch on a real phone.
