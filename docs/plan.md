# Plan

## State: complete game (0.5.0)

Six dishes from the agar plate to the way out of the lab, each with its own rule, enemy,
colors and page of mutations. 64 nodes on six pages, five forks that can be turned for
free between runs. Every dish ends with its own celebration, the last one with an epilogue.
The screen is a workbench: lit slate, instruments that belong to the dish, dials and vials
as readouts, the mutation web seen through a microscope. Credits with the licenses, a store
button in the demo, a layout for phones, every screen in reach of a gamepad, sounds in
several takes, a setting for simple graphics. Demo builds end at dish 1.

Saves of 0.1.0 load without a change of the format and go on in dish 3.

Length: the bot needs about 56 to 62 runs and 40 minutes inside runs (`balance_probe`, three
styles, five seeds). With the web and the summaries in between and the slower learning of a
person this is an estimate of about two hours. No person has played it through yet.

Checked by: unit tests for every rule class, seeded bot campaigns as balance test, scene
runner tests of the game flow, a scripted playtest with real input that also plays the whole
campaign to the epilogue, a frame time bench. Numbers are in `docs/testing.md`.

## Known weak points

1. Balance and length are tuned against bots, not people. A person who understands a dish
   at once is faster, one who does not read the news of a dish is slower.
2. Nobody has listened to the sounds with intent yet. Tests prove levels, no clipping and a
   clean loop, not that they are pleasant. There is no composed music.
3. Once the page of a dish is fully grown the dish falls in well under a minute. The tension
   is in the runs before that.
4. The last tiers of dish 2 and the lab are busy: lamp, ice, needle and rivals at once.
5. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
6. The phone layout is checked in a window of a phone's shape, not on a phone. The shader was
   measured on a desktop GPU only.
7. `dish_sim.gd` sits at the 600 line lint limit.
8. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game. The store button says that the page is on its way until
   `GameConfig.STORE_URL` is set.

## Next

1. Human playtest (5 people: first 15 minutes, then the whole game). Watch for: do they find
   pull, cut and burst without reading; do they turn a fork; where do they stop.
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Steam page, real `STORE_URL`, own app id, achievements in Steamworks (`docs/release.md`).
4. Frame time and touch on a real phone.
