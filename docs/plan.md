# Plan

## State: complete game (0.9.0)

Six dishes from the agar plate to the way out of the lab, each with its own rule, enemy, room,
instruments, challenges and page of mutations. 64 nodes on six pages, five forks that can be
turned for free between runs. Every dish ends with its own celebration, the last one with an
epilogue. Demo builds end at dish 1.

New in 0.9.0: a finished mat steps back, so the front, rivals and blows of the last stand lead even
in a full dish; quick answers make a dish furious, which pays more and hits harder; the sides of the
growth and spore forks play differently in every dish, and every side says in the web who it is
for; the hint line and the panels keep clear of the ring and of each other; fruiting bodies and
rivals are drawn anew.

New in 0.8.0: every dish has a last stand of its own, made from its own hazard, and a good player
who ignores it loses; each side of a fork is made for a way to play; the eaten dish stays on the
screen alone and the summary moved to a narrow column; the instruments on the benches and the
mutation web have solid bodies, glass and wear; the mat no longer flashes and pumps as a whole.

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

Length measured with bots: 47 runs and 32 minutes inside runs for an active player, 62 and 43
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
3. The assaults of the last stand and their fury are tuned with bots. The good one never
   hesitates, so it still takes nearly every dish: it has to work a quarter longer and gets hit, but
   it seldom loses. Dish 6 presses it least. Nobody has asked people whether a stand is tense.
4. For a player who cuts, cushion and runner are equally fast in dish 1, 4, 5 and 6, and so are reaper
   and shepherd over the whole game (`docs/gdd.md`). The runs feel different, the clock does not.
5. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
6. The phone layout is checked in a window of a phone's shape, not on a phone. Simple graphics
   was measured on a desktop card only.
7. The little pictures in the mutation panel are still simpler than the dish they explain.
8. `dish_sim.gd`, `mutation_web.gd`, `dish_overlay.gd` and `tools/autoplay.gd` sit at the 600 line
   lint limit.
9. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game. The store button says that the page is on its way until
   `GameConfig.STORE_URL` is set.

## The ten worst things a buyer meets

Listed for 0.9.0 from a playthrough by script, first launch to the ending. Fixed: (1) in a full dish
the glowing mat hid what threatened it; (2) the last stand asked nothing of a good player; (3) two of
the five forks were a matter of taste; (4) hint, legend and stand panel lay over the ring, the
instruments and each other; (5) toadstools and rivals looked like clip art in a dish that does not.
Also fixed: ghosts of the panels behind an eaten dish, and small gains counted out loud in the middle
of the last stand. Still there: (6) no composed music; (7) the little pictures in the mutation
panel; (8) the first two runs leave seconds in which a colony without energy just creeps; (9) the
summary, the web and the next drop are three screens between two runs of forty seconds; (10) the
pipette and the queen are simpler than the colony around them.

Beside the games it is compared with (from what is known of them, not from a session side by side):
Nodebuster is faster from run to run, its picture is abstract and never hides a target, and its
numbers grow more wildly; Sporefall reads almost as fast now and asks for more decisions in a run. To
The Core has a longer tree with more to unlock after the ending; here it ends with the sixth dish.
Mushroom 11 makes cutting the whole game and builds every place around it; here cutting is one of
three verbs, but with cushion and reaper it can carry a whole game.

## Next

1. Human playtest (5 people: first 15 minutes, then the whole game). Watch for: do they find
   pull, cut and burst without reading; do they turn a fork; where do they stop.
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Steam page, real `STORE_URL`, own app id, achievements in Steamworks (`docs/release.md`).
4. Frame time and touch on a real phone.
