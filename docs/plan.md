# Plan

## State: first playable slice (0.1.0)

Playable from the main menu: start, play a run with mouse, touch style gestures, keyboard
or gamepad, see the summary and records, spend biomass in the mutation web, play again,
consume dish 1, see the ending, enter dish 2. Progress is saved after every run and every
purchase and restored on start. English and Slovak. Demo build ends at dish 1 with a
wishlist screen.

Checked by: unit tests for every rule class, a seeded bot campaign as balance test,
scene runner tests of the game flow, a scripted playtest that plays the whole loop in a
real window with screenshots, a frame time bench. Numbers are in `docs/testing.md`.

## Known weak points

1. Balance is tuned against a bot, not people. The bot never prunes, so the worth of the
   cut verb is unproven; it may be a verb players ignore. Needs a real playtest and probably
   a stronger reason to cut (for example dead ends that drain the colony).
2. The mycelium look is good in the first half of a run and flat when the dish is nearly
   full: a wide teal mass with jagged bright edges. The shader needs a second pass for the
   late game (veins by depth, slower pulse, less edge noise).
3. Dish 2 is a start, not a level: one hazard, two mutations, the same nutrient layout
   logic. After it is consumed there is nothing new, only harder tiers.
4. Sound is all generated tones. It works as feedback but has no character, and there is
   no music, only an ambient loop.
5. The mutation web shows unknown nodes as identical dots; with about 70 nodes it will need
   zoom or pan, and the detail panel hides part of the dish on narrow screens.
6. Touch is covered by mouse emulation only. Not run on a phone; no safe area handling, no
   portrait layout.
7. `dish_sim.gd` sits at the 600 line lint limit.

## Next

1. Human playtest of the slice (5 people, first 15 minutes, watch for: do they find pull,
   cut and burst without reading; when do they first buy; where do they stop).
2. Make pruning matter, then retune costs with the probe.
3. Late game shader pass and a takeover that is drawn by the colony itself.
4. Dish 2 as a full dish: own nutrient layout, 8 to 10 own mutations, own ending beat.
5. Dishes 3 to 5 and the lab breakout ending; web to about 70 nodes.
6. Music and a recorded sound pass.
7. Steam page, real `STORE_URL`, GodotSteam binaries, achievements in Steamworks
   (`docs/release.md`).
8. Android export, real touch test, portrait layout.
