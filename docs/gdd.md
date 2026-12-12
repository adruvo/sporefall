# Sporefall - game design

Short incremental game with an ending. Target: Steam, 4.99 USD, a 4 to 5 hour arc over five
dishes; mobile later, so every interaction works with one finger. References: Nodebuster,
Digseum, A Game About Feeding a Black Hole, Tower Wizard.

## Hook

Glowing mycelium eats a petri dish while the player steers it and cuts it. Passive "watch it
grow" games did badly, so a run is active from the first second to the last: the colony
does nothing clever by itself and the three verbs decide how much of the dish it takes.

## One run

About 35 seconds (up to 45 with mutations) on a round dish.

1. Drop the spore anywhere on bare agar. Seven hyphal tips grow out.
2. Hold to pull every tip within reach toward the pointer. Pulled tips also grow faster.
   Pulling drains energy; energy refills while you let go, from nutrients and from pruning.
3. Swipe fast across branches to prune them. The cut cells and the life of the cut tips are
   shared among the tips that are left, and some energy comes back.
4. Tap a patch that is at least half covered to burst it: the patch is sacrificed and three
   or more spores fly out and seed new colonies where they land.

The run ends when the clock runs out or when the dish is 90 percent covered.

## What is in a dish

| Thing | Look | Rule |
| --- | --- | --- |
| Nutrient node | amber bead, four sizes | Pays 5 / 12 / 30 / 80 biomass, sprouts new tips, gives energy. Eating the next one within 2.5 s raises the chain: +20 percent each, at most x3. The pop sound rises in pitch along the chain. |
| Rival colony | magenta blob with a ringed core | Grows slowly, bites mycelium next to it. Ordinary cells are easy to take, the core is five times as tough. Taking the core dissolves the whole colony and pays a bounty. |
| Antibiotic disc | pale haze | Twice as tough as agar; tips die in it. Passable with the resistance mutation. |
| UV lamp (dish 2) | violet wedge that sweeps around | Burns mycelium under it. Melanin lowers the burn; photophobia makes tips outside the light faster. |

Biomass comes from nutrients (most of it early), from coverage (1 per 160 cells at a new
peak), from rival bounties and from the bonus for consuming a dish.

## Between runs

The run summary shows coverage, biomass, longest chain and dissolved colonies, with a
"Record" mark on each one that was beaten. Then the mutation web.

The web has 29 nodes on five arms around the spore (designed to grow to about 70 at 1.0):

| Arm | Nodes | What it does |
| --- | --- | --- |
| Growth | vigor, pace, dense, tips, fork*, mat*, photophobia* | longer lived and faster tips, more tips, narrow forks, a mat that fills in behind the tips |
| Feeding | appetite, sense*, sprout, combo, chain*, rich | richer nutrients, tips that smell food, longer chains, chain reactions that jump to the next node, more nodes in the dish |
| Spores | burst, range, cooldown, jump*, twin* | more and farther spores, tired tips that throw a spore ahead instead of dying, a mirrored second starting colony |
| War | enzymes, bounty, toxin*, symbiosis*, resistance*, melanin | faster attacks, toxin aura, dissolved rivals join the colony, growth through antibiotics, UV protection |
| Control | energy, pull, regen, cut, time | more energy, stronger pull, better pruning, a longer run |

Nodes marked * change a rule instead of a number and carry the badge "Changes the rules".
A node shows what it does now and what the next level gives before it is bought. Nodes
further out are hidden until a neighbour is owned, so there is something to uncover. Costs
are `base * 3.0 * growth^level`.

## Progress and retention

- A dish gets harder by tier, based on runs played on it (after 0, 2, 4, 7 and 10 runs):
  more and bigger nutrients, then the first rival, crystals, antibiotics, more rivals. Each
  new tier is announced once with a toast, so something new appears every 2 to 3 runs.
- The rim of the dish is a progress ring with a tick at 90 percent, and the HUD shows the
  percentage and the best so far.
- Records for coverage, biomass, chain and kills. No leaderboard.
- Hints teach by doing: drop, then pull, then burst, then prune, then rivals. Each one
  disappears for good once the player has done the thing.

## Dishes

| # | Name | Hazard | In the slice |
| --- | --- | --- | --- |
| 1 | Agar plate | rivals, antibiotics | complete, five tiers |
| 2 | UV chamber | sweeping lamp | playable start: five tiers, two own mutations |
| 3 | Cold room | growth slows away from heat lamps | planned |
| 4 | Bioreactor | stirring current moves spores and nutrients | planned |
| 5 | The lab | the dish breaks; the colony spreads over the bench and out of the lab | planned ending |

Consuming dish 1 plays the takeover (a wave of light from the middle to the rim), then the
summary, then the ending screen. In the demo that screen is a friendly "wishlist the full
game" card and dish 2 stays closed. In the full build it opens the UV chamber.

## Numbers of the slice

Measured with the campaign bot over 8 seeds: first run 50 to 90 biomass and 11 to 16
percent coverage, first purchase after run 1, dish 1 consumed on run 13 or 14 (about 12
minutes of run time, 20 to 30 minutes with the web, summaries and a human who is not a
bot), dish 2 holds for one or two runs and falls after melanin is bought.

## Look and sound

Dark lab glass, luminous teal mycelium that pulses along its depth, amber nutrients,
magenta rivals, violet lamp. The dish is a 192 x 192 cell grid drawn by one shader: blur
taps and a noise warp make cells into organic shapes, a halo adds glow, young growth is
brighter than old. All sounds are generated in code. Display font Unbounded, text font
Outfit (both OFL). Screen shake, hit-stop and motion respect the settings.

## Money

Premium on Steam with a free demo (feature tag `demo`). Free with one unlock on mobile.
No ads, no paid random rewards, no store calls in the slice.
