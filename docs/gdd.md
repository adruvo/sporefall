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
   Pulling also thickens the mat by a fifth, so it pays even when all food is gone.
   Pulling drains energy; energy refills while you let go, from nutrients and from pruning.
3. Swipe fast across old growth to prune it. Growth older than 3 seconds holds sap, veins
   hold twice as much, fresh growth holds none. Freed sap starts a surge: the mat spreads
   twice as fast, tips run faster, sap glows through the veins and one new shoot
   breaks out of the edge for every 9 sap. The surge lasts up to 5.5 seconds and some energy
   comes back. A swipe counts as one cut. Cutting again while the surge runs frees nothing
   and shortens the surge, so one good cut beats slashing around blindly.
4. Tap a patch that is at least half covered to burst it: the patch is sacrificed and three
   or more spores fly out. Each one roots as a small patch with tips of its own.

The run ends when the clock runs out or when the dish is 90 percent covered.

## What is in a dish

| Thing | Look | Rule |
| --- | --- | --- |
| Nutrient node | amber bead, four sizes | Pays 5 / 12 / 30 / 80 biomass, sprouts new tips, gives energy. Eating the next one within 2.5 s raises the chain: +20 percent each, at most x3. The pop sound rises in pitch along the chain. |
| Rival colony | magenta blob with a ringed core | Grows slowly, bites mycelium next to it. Ordinary cells are easy to take, the core is five times as tough. Taking the core dissolves the whole colony and pays a bounty. |
| Antibiotic disc | pale haze | Twice as tough as agar; tips die in it. Passable with the resistance mutation. |
| UV lamp (dish 2) | violet wedge that sweeps around, two of them on the last tier | Burns mycelium under it. |
| Plate (dish 2) | glass hexagon with a dark wedge behind it | Its shadow is safe from the lamp. Grow in the shadows, cross the light in between. |
| Sun bloom (dish 2) | folded amber bud that opens into a flower | Worth 55, but can only be eaten while the lamp has just opened it. Never grows in a shadow. |
| Flash mark (dish 2) | red ring that closes for 2.7 s | Then everything inside is scorched. Bursting the marked patch in time saves it as extra spores and pays biomass. |
| Light fed rival (dish 2) | the same magenta blob | Grows faster while the lamp is on it and starves in the dark. |

Biomass comes from nutrients (most of it early), from coverage (1 per 160 cells at a new
peak), from rival bounties and from the bonus for consuming a dish.

## Between runs

The run summary names the mark that was reached ("40% reached!"), shows the coverage on a
bar with all marks and how much is missing to the next one, the biomass, and what the next
mutation still costs. Rows that say nothing are left out: no chain under 3, no dissolved
colonies when there were none. The green button is the useful one: the mutation web when
something can be bought, otherwise the next run.

The web has 36 nodes on five arms around the spore (designed to grow to about 70 at 1.0).
Nine of them belong to dish 2 and only open there; they are in italics:

| Arm | Nodes | What it does |
| --- | --- | --- |
| Growth | vigor, pace, dense, tips, fork*, mat*, *photophobia*\*, *photosynthesis*\* | longer lived and faster tips, more tips, narrow forks, a mat that fills in behind the tips |
| Feeding | appetite, sense*, sprout, combo, chain*, rich, *sun nectar*, *long noon* | richer nutrients, tips that smell food, longer chains, chain reactions that jump to the next node, more nodes in the dish |
| Spores | burst, range, cooldown, jump*, twin*, *ash spores*\* | more and farther spores, tired tips that throw a spore ahead instead of dying, a mirrored second starting colony |
| War | enzymes, bounty, toxin*, symbiosis*, resistance*, *melanin*, *wide umbra* | faster attacks, toxin aura, dissolved rivals join the colony, growth through antibiotics, UV protection |
| Control | energy, pull, regen, cut, time, *capacitor*\*, *biofilm lens* | more energy, stronger pull, better pruning, a longer run |

The dish 2 set plays together: melanin holds the burn back, photosynthesis turns the light
it holds back into energy, ash spores turn burnt cells into new colonies, the capacitor
turns a flash that hits into full energy and a surge, the umbra and the lens make room to
grow, nectar and noon make the blooms pay.

Nodes marked * change a rule instead of a number and carry the badge "Changes the rules".
A node shows its price in the web, and what it does now and what the next level gives
before it is bought. Only nodes that can be grown are shown, plus a small dot for what comes
right behind them: the first visit offers five choices, not 36. The web zooms out as it
opens up. Costs are `base * 3.2 * 1.7^(ring - 1) * growth^level` (dish 2 nodes have a
flat factor of 0.75 instead of the ring): first picks are cheap, the
outer rings are something to save for.

## Progress and retention

- A dish gets harder by tier, based on runs played on it (dish 1 after 0, 2, 3, 5 and 8
  runs, dish 2 after 0, 1, 2, 3 and 5):
  more and bigger nutrients, then the first rival, crystals, antibiotics, more rivals. Each
  new tier is announced once with a toast, so something new appears every 2 to 3 runs.
- Marks at 20, 40, 60 and 90 percent (`DishGoals`). The first run that reaches a mark pays
  40, 90 or 180 biomass once; the last mark consumes the dish. The rim of the dish is the
  progress ring with these marks, the HUD names only the next one. There is always a near
  goal, not one far away at 90 percent.
- Records for coverage, biomass, chain and kills. No leaderboard.
- Hints teach by doing: drop, then pull, then burst, then prune, then rivals. A marker in
  the dish shows the exact spot where it works right now, and a hint waits until there is
  such a spot. Each one disappears for good once the player has done the thing.
- The HUD grows with the player: energy and spore meters, the gesture legend and the
  mutations button appear once they mean something.
- Colors have one meaning: amber is food and biomass, magenta is a rival, red is danger,
  bright teal is the colony and its surge. Decoration uses none of the first three.

## Dishes

| # | Name | Hazard | In the slice |
| --- | --- | --- | --- |
| 1 | Agar plate | rivals, antibiotics | complete, five tiers |
| 2 | UV chamber | lamps, plate shadows, sun blooms, flash marks, light fed rivals | complete, five tiers, nine own mutations, own colors and ending text |
| 3 | Cold room | growth slows away from heat lamps | planned |
| 4 | Bioreactor | stirring current moves spores and nutrients | planned |
| 5 | The lab | the dish breaks; the colony spreads over the bench and out of the lab | planned ending |

Consuming a dish plays the takeover: the colony itself grows over everything that is left,
rivals and discs too, and its vein tree lights up from the first spore to the rim. Then the
summary, then the ending screen. In the demo that screen is a friendly "wishlist the full
game" card and dish 2 stays closed. In the full build it opens the UV chamber.

## Numbers of the slice

Measured with the campaign bot (`tools/balance_probe.gd`, `bot_and_balance_test.gd`):

| Play style (64 seeds) | First mark (20%) in run | Runs to consume dish 1 | Before the quality round |
| --- | --- | --- | --- |
| passive: drops the spore and watches | 9.0 | 17.4 | 14.9 |
| novice: pulls half of the time, bursts now and then, never cuts | 3.6 | 13.5 | 13.2 |
| pulls and bursts, never prunes | 1.8 | 13.2 | 13.5 |
| careless: pulls, bursts and slashes blindly | 1.0 | 9.1 | 10.7 |
| active: pulls, bursts and prunes ripe growth | 1.0 | 8.1 | 10.4 |

The first run pays for a first purchase. Dish 2 takes the active bot another 8 to 9 runs.
With the shears alone a colony on an early tier covers almost three times as much as one
that is left alone, so the first cut a player tries on old growth is visibly worth it.

## Look and sound

Dark lab glass. Dish 1 is luminous teal, dish 2 acid lime on violet agar in a violet room.
Amber nutrients, magenta rivals. The dish is a 192 x 192 cell grid drawn by one shader: a
cubic filter turns cells into smooth edges, fine fibers follow the direction of growth,
young tips are bright and old mass is deep, light from one side gives the mat a soft height
on the agar, eaten nutrients leave scars. Veins are real: every cell hangs on the cheapest
way back to the first spore, and the more of the colony hangs on a cell the brighter it
carries. A slow pulse runs along them, sap runs along them during a surge.

All sounds are generated in code and layered from plucks and filtered noise: a wet gulp
with a note that climbs a scale along an eat chain, two blades for a cut, rising sap for a
surge, a pop and a whoosh for a burst. Under it lies a breathing drone with distant drops,
and a faster bed that fades in as the dish fills. Display font Unbounded, text font Outfit
(both OFL). Screen shake, hit-stop and motion respect the settings.

## Money

Premium on Steam with a free demo (feature tag `demo`). Free with one unlock on mobile.
No ads, no paid random rewards, no store calls in the slice.
