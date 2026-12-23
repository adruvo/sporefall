# Plan

## State: complete game (0.8.0)

Six dishes from the agar plate to the way out of the lab, each with its own rule, enemy, room,
instruments, challenges and page of mutations. 64 nodes on six pages, five forks that can be
turned for free between runs. Every dish ends with its own celebration, the last one with an
epilogue. Demo builds end at dish 1.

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

Length measured with bots: 49 runs and 34 minutes inside runs for an active player, 61 and 42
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
3. The assaults of the last stand are tuned with a bot that never answers them and one that
   always does. Nobody has asked people whether the hint is enough to understand each one.
4. Growing with the runner or the cushion is still the closest of the five forks: about a second
   and a half over a whole dish for a player who pulls. Most of what cutting gains with the
   cushion comes from dish 2.
5. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
6. The phone layout is checked in a window of a phone's shape, not on a phone. Simple graphics
   was measured on a desktop card only.
7. The hint line covers the lowest part of the ring for the seconds it is shown, and on a phone
   the taller panel of the last stand covers the instrument below it. The little pictures in the
   mutation panel are simpler than the dish they explain.
8. `dish_sim.gd`, `mutation_web.gd`, `dish_overlay.gd` and `tools/autoplay.gd` sit at the 600 line
   lint limit.
9. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game. The store button says that the page is on its way until
   `GameConfig.STORE_URL` is set.

## The ten worst things a buyer meets

Listed for 0.8.0 from a playthrough by script, first launch to the ending. Fixed: (1) six dishes
ended with the same last stand; (2) the summary covered the dish the player had just won; (3) flat
instruments beside a lit colony; (4) the whole mat flashed and pumped; (5) the mutation web, seen
between every two runs, was a flat diagram; (6) mutations that kept a surge running for ever, so
that a cut was worth nothing. Still there: (7) no composed music; (8) the hint line covers the
lowest part of the ring; (9) the little pictures in the mutation panel are plain; (10) the first
two runs leave seconds in which a colony without energy just creeps.

Beside the games it is compared with (from what is known of them, not from a session side by side):
Nodebuster is faster from run to run and its numbers grow more wildly, Sporefall asks for more
decisions in a run. To The Core has a longer tree with more to unlock after the ending; here it
ends with the sixth dish. Mushroom 11 makes cutting the whole game; here cutting is one of three
verbs, and only some mutations make it the main one.

## Next

1. Human playtest (5 people: first 15 minutes, then the whole game). Watch for: do they find
   pull, cut and burst without reading; do they turn a fork; where do they stop.
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Steam page, real `STORE_URL`, own app id, achievements in Steamworks (`docs/release.md`).
4. Frame time and touch on a real phone.
