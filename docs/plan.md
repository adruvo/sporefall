# Plan

## State: slice, second round (0.1.0)

Playable from the main menu: start, play a run with mouse, touch style gestures, keyboard
or gamepad, see the summary and records, spend biomass in the mutation web, play again,
consume dish 1, see the ending, play dish 2 as a second chapter and consume it. Progress is
saved after every run and every purchase and restored on start. English and Slovak. Demo
build ends at dish 1 with a wishlist screen.

Done in the second round: the late game look (real vein tree, age colors, takeover grown by
the colony), pruning that pays (sap, surge, shoots), dish 2 with five mechanics of its own
and nine mutations, layered sounds, the GodotSteam adapter from the template.

Done in the quality round: near goals at 20, 40, 60 and 90 percent, hints with a marker on
the spot, a web that shows only what can be grown, a HUD that grows with the player, prices
in the web, one meaning per color, an ending that leaves the eaten dish in view, a first
upgrade that is felt in the next run, pruning that rewards looking.

Checked by: unit tests for every rule class, seeded bot campaigns in five play styles as
balance test, scene runner tests of the game flow, a scripted playtest that plays the whole
loop in a real window with screenshots, a frame time bench, a read-only check against the
real Steam client. Numbers are in `docs/testing.md`.

## Known weak points

1. Balance is tuned against bots, not people. The active bot prunes every 1.5 seconds; a
   person will prune less and learn later which growth is ripe. After the first hint
   nothing but the glow tells ripe growth from young growth.
2. Nobody has listened to the sounds with intent yet. Tests prove levels, no clipping and a
   clean loop, not that they are pleasant. There is still no composed music.
3. Dish 2 is busy on the last tiers: lamp, shadows, blooms, flashes and rivals at once. The
   lamp cuts straight edges into the mat, which reads well but looks less organic.
4. Cutting or bursting the first spore away breaks the vein tree for a moment until it is
   rebuilt from the nearest living cell.
5. With about 70 nodes the mutation web will need pan on top of the zoom.
6. Touch is covered by mouse emulation only. Not run on a phone; no safe area handling, no
   portrait layout. The shader was measured on a desktop GPU only.
7. `dish_sim.gd` sits at the 600 line lint limit.
8. Steam writes (stats, achievements, scores) are off until there is an own app id and were
   never sent from this game.

## Next

1. Human playtest of the slice (5 people, first 15 minutes, watch for: do they find pull,
   cut and burst without reading; when do they first buy; where do they stop).
2. Listen to and adjust the sounds with headphones and speakers; music.
3. Dishes 3 to 5 and the lab breakout ending; web to about 70 nodes.
4. Steam page, real `STORE_URL`, own app id, achievements in Steamworks
   (`docs/release.md`).
5. Android export, real touch test, frame time on a phone, portrait layout.
