# Sporefall - game design

Short incremental game with an ending. Target: Steam, 4.99 USD, a 2 to 3 hour arc over six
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

The run ends when the clock runs out or when the dish has been taken: 90 percent covered, no
resistant strain on it, and held through the last stand.

### The last stand

A dish that is as good as taken fights back (`LastStand`). The ring on the rim turns to gold and
starts to close; until it has closed, the colony must keep its ground. It takes half of the
time that is left, at most 15.5 seconds: whoever gets there on the last second has won at once, a
strong colony that is early has to earn its dish. While more than 7 percent of the dish below the
goal is missing or a strain stands, the ring turns red and runs back, a little slower than it
closes, and the clock keeps running. A stand that fails still counts as the coverage it reached.

Every dish fights with an assault of its own (`StandAssault`), built from the hazard the player
has learned there. Every blow is announced where it will land, and one verb answers it. An
answered blow pays biomass; one that lands takes ground that stays lost for a while.

| Dish | Assault | What it does when nobody answers | The answer |
| --- | --- | --- | --- |
| 1 | The queen | a rival queen comes down in the mat, swallows it from inside and calls daughters that hold up the ring | burst at her edge or pull tips into her: she shrinks to a stump and calls nobody for a while |
| 2 | The storm | flashes in rows of three, each leaves barren gel | burst the marked spots before the flash |
| 3 | The glaciers | two tongues of ice at a time run from the rim to the middle | a burst beside the head breaks the whole tongue |
| 4 | The school | a school of swimmers grazes a lane through the mat | one cut across the school, along the dashed line |
| 5 | The outbreak | two needles at once, and the virus runs without a pause | burst the marks, or the sick patch before it spreads |
| 6 | The restart | the sockets load up one after another and burn everything around them | hold the pull on the loading socket until it chokes |

A card in the panel names the assault and its answer in one line, and a dashed line, a blade or a
mark in the dish shows where.

**Fury.** Whoever answers quickly makes the dish angry. An answer in the first moments of a
warning stings, a late one does not, and it takes a wave or so of quick answers for one of three
steps. An angry dish pays half again as much for every step, but it sends more blows, sooner after
one another and with a shorter warning, and a blow that lands on the second or third step tears
the closing ring open again. Any blow that lands calms the dish at once, and so does time. So the
storm meets the player who can deal with it; somebody who struggles never sees it, and after two
blows in a row that got through the next wave is one smaller. Flames on the card show the steps,
and one word over the middle names the moment.

### What keeps a strong colony busy

A colony with every mutation used to eat a dish in a quarter of a minute without a hand. Four
rules answer its strength:

- **A large mat dozes off.** It only creeps on its own (`Drive`). Pulling wakes it, a good cut
  or a burst wakes it fully for a few seconds. The mat loses its light when it sleeps, so the
  player sees it. Small colonies never notice this rule.
- **Resistant strains.** At certain shares of the dish a pipette marks a spot for three and a
  half seconds and drops a strain there. A burst on the mark catches it: spores and biomass.
  Once it is down it eats the mat as fast as the mat grows, and the dish cannot fall while it
  stands. Only pulled tips get into its core, a cut kills what it severs from the core, a burst
  next to the core breaks it. One alarm at a time: no drop while another danger is running.
- **Hazards keep pace.** Lamp, ice, swimmers and virus get stronger with the covered share.
- **Thin gel.** On late tiers less of the growth beyond the creep gets through.

Every second to spare adds 1.8 percent to the payout of a dish that falls (at most 25
seconds count), so waiting for the clock never pays more than taking the dish.

An idle player with every mutation loses every dish; an active one reaches the goal after 9 to
12 seconds of a 45 second clock and has the dish after 22 to 28 (`late_run_test.gd`).

### Challenges

Three per dish, each paid once: the trick of the dish (dissolve rivals, eat sun blooms, shatter
ice, slash swimmers, stop the needle, kill machines), catching strains, and a dish that falls
with 12 seconds to spare (20 before 0.7.0, when there was no last stand). They stand in the left panel from the third run on, with their count.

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

A dish that falls for the first time stays on the screen alone, with its fruiting bodies and its
stamp, until the player taps. The summary is a narrow column where the readouts were, so the dish
stays in view, eaten or not.

The run summary names the mark that was reached ("40% reached!"), shows the coverage on a
bar with all marks and how much is missing to the next one, the biomass, and what the next
mutation still costs. Rows that say nothing are left out: no chain under 3, no dissolved
colonies when there were none. The green button is the useful one: the mutation web when
something can be bought, otherwise the next run.

The web has 64 nodes on six pages. The first page is the colony itself, five arms around the
spore. Every later dish opens a page of its own with the adaptations to that dish, so no page
is ever crowded and the nodes stay large enough for a finger.

| Page | Nodes | What is on it |
| --- | --- | --- |
| Colony | 27 and five forks | growth, feeding, spores, warfare, control |
| UV chamber | *photophobia*\*, *melanin*, *photosynthesis*\*, *sun nectar*, *long noon*, *ash spores*\*, *wide umbra*, *capacitor*\*, *biofilm lens* | live with the lamp |
| Cold room | *antifreeze*, *furnace*\*, *icebreaker*, *old wood*\*, *ember* | live with the frost |
| Bioreactor | *anchor*, *slipstream*, *sticky hyphae*\*, *barbs*\*, *mucus* | live in the current |
| Blood agar | *septa*, *immune memory*\*, *apoptosis*\*, *thick scab*, *fever*\* | live with the virus |
| The lab | *corrosion*, *adrenaline*, *legion*\* | break the machines |

Nodes marked * change a rule instead of a number and carry the badge "Changes the rules".

### Forks: one or the other

At the end of every arm of the first page the web forks. The two nodes of a fork cannot live
in the same colony. Paying for the fork grows one of them; from then on the player may turn
the fork to the other side for free before any run. So a fork is a decision about how to play
the next dish, not a trap that ruins a save. Each side takes something away.

| Fork | One side | The other side |
| --- | --- | --- |
| Growth | **Runner**: more tips that last a third longer. Pulled, they run more than twice as fast and nothing slows them: not the cold, the current, the lamp or scabs. Let go and the mat slows to half its pace | **Cushion**: hands off. While nobody pulls the mat thickens more than twice as fast, dozes off much later, and wounds close in half the time. A third of the tips, slower, and pulling hardly wakes it |
| Feeding | **Hoarder**: food pays half again as much and stays in the mat as honey, a burst opens it for more biomass and spores; it sprouts nothing | **Glutton**: food pays two fifths less, but every bite taken while the player pulls starts a long surge |
| Spores | **Mortar**: for whoever waits and aims. A burst is rare and throws one heavy spore at the worst thing close by: it breaks discs, ice, rivals and blows of the last stand. A hit reloads it almost at once and sets the whole mat growing for a few seconds, a miss tires the mat | **Cloud**: for whoever taps without a pause. Twice the spores, ready almost three times as often, close by and in small patches. While one burst follows the other the mat grows faster, in every pause it grows slower (`BurstTempo`) |
| Warfare | **Parasite**: thorns, attacks more than twice as fast, a dissolved rival fills the energy and starts a surge, but is bitten twice as much | **Fortress**: armor plates, a fraction of bites, ice, virus and burns gets through, four fifths of the mat live through a wound of the last stand, and more may be missing when it ends, but attacks a fifth slower |
| Control | **Shepherd**: pulling costs two fifths, reaches the whole dish, spreads the mat a third faster while it lasts and keeps it wide awake, surges are a seventh as long | **Reaper**: the blade is more than twice as wide, surges are almost three times as long and wake the mat, pulling costs more, spreads a third as much and wakes it less |

Which side is right depends on how the player plays, and then on the dish. Measured with bots that
lean on one habit, hardest tier, everything else grown, means over all six dishes (8 seeds,
`late_probe.gd -- --hands`, 0.9.0, 2026-12-24), seconds until the dish falls:

| Hand | Made for it | The other side |
| --- | --- | --- |
| Pulls all the time | runner 29.2 | cushion 32.4 |
| Mostly cuts | cushion 29.8 | runner 32.9 (never takes dish 2) |
| Pulls to food | glutton 28.1 | hoarder 30.4 |
| Bursts for biomass | hoarder 10,000 biomass | glutton 5,700 biomass, as fast |
| Taps without a pause | cloud 28.3 | mortar 31.4 |
| Waits and aims | mortar 24.7 | cloud 31.3 |
| Answers every danger | parasite 25.5 | fortress 30.8 |
| Ignores the last stand | fortress 33.4 | parasite 44.0, takes no dish 4 and 6 |
| Pulls all the time | shepherd 29.2 | reaper 32.6 |
| Mostly cuts | reaper 29.9 | shepherd 29.8 |

The same dish by dish for the two forks that used to be a matter of taste, seconds that the side
made for the hand is ahead:

| Hand and side | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Pulls: runner before cushion | 4.7 | 2.5 | 1.9 | 0.8 | 0.2 | 9.5 |
| Cuts: cushion before runner | -1.2 | 13.2 | 7.9 | -0.5 | -0.8 | 0.1 |
| Taps: cloud before mortar | 2.1 | 3.1 | 0.3 | 1.3 | 6.0 | 5.9 |
| Aims: mortar before cloud | 5.0 | 10.8 | 2.3 | 3.5 | 6.6 | 11.7 |

A player who cuts gains nothing from the cushion in dish 1, 4, 5 and 6, and the reaper is as fast as
the shepherd for them; what differs there is how the run is played, not how long it takes.

`fork_hands_test.gd` holds these, `late_run_test.gd` that the sides also look different: tips, open
edge, spores, surges, honey, cells lost to hazards.

A page that is still sealed can be opened: it shows the color of its dish, how many nodes wait
behind the frosted glass, one sentence of promise and the danger as a small moving picture.
Every node shows itself at work in the same way: two lanes, without it and with it.

A node shows its price in the web, and what it does now and what the next level gives
before it is bought. Only nodes that can be grown are shown, plus a small dot for what comes
right behind them: the first visit offers five choices, not 64. The web zooms out as it
opens up. Costs are `base * 3.2 * 1.7^(ring - 1) * growth^level` on the first page; the
later pages have a flat factor per dish instead of the ring.

## Progress and retention

- A dish gets harder by tier, based on runs played on it (dish 1 after 0, 2, 3, 5 and 8
  runs, dish 2 after 0, 1, 2, 3 and 5):
  more and bigger nutrients, then the first rival, crystals, antibiotics, more rivals. Each
  new tier is announced once in the left panel, so something new appears every 2 to 3 runs.
- Marks at 20, 40, 60 and 90 percent (`DishGoals`). The first run that reaches a mark pays
  40, 90 or 180 biomass once; the last mark consumes the dish. The rim of the dish is the
  progress ring with these marks, the HUD names only the next one. There is always a near
  goal, not one far away at 90 percent.
- Records for coverage, biomass, chain and kills. No leaderboard.
- Hints teach by doing: drop, then pull, then burst, then prune, then rivals. A marker in
  the dish shows the exact spot where it works right now, and a hint waits until there is
  such a spot. Each one disappears for good once the player has done the thing.
- The HUD grows with the player: energy and spore meters, the gesture legend and the
  mutations button appear once they mean something. The legend leaves after twelve runs (six on a
  phone) and stays in the pause menu.
- The eye has an order: the colony, then the danger of the moment, then food, the pointer,
  numbers, readouts. A ring always means danger; what goes well glows and sparks. There are never
  more than two numbers in the dish at once, and the word "Surge!" teaches three times and then
  leaves it to the golden veins.
- Colors have one meaning: amber is food and biomass, magenta is a rival, red is danger,
  bright teal is the colony and its surge. Decoration uses none of the first three.

## Dishes

Six dishes. Each one has its own light, its own ground, one rule that changes how to grow and
one enemy that changes how to cut or burst. The verbs never change, what they are good for
does.

| # | Name | Rule | Enemy | What the player learns to do |
| --- | --- | --- | --- | --- |
| 1 | Agar plate | clean gel, food decides the way | rival colonies, antibiotic discs | pull to food, cut old growth, reach the core |
| 2 | UV chamber | only shadow is safe | the lamp, flash marks, light fed rivals | grow in the dark, burst what is about to burn |
| 3 | Cold room | growth crawls away from the warm coil, and the warmth moves on | ice that grows in from the rim over the colony | follow the heat, burst next to ice to shatter it |
| 4 | Bioreactor | the medium turns: tips, spores and food drift with it | swimmers that graze on the mat | grow a net across the stream and let the food come, slash the swimmers |
| 5 | Blood agar | a cut leaves a scab that nothing crosses for a while | a virus that runs through connected growth, fastest along the veins | cut a firebreak ahead of it, or burst the sick patch in time |
| 6 | The lab | lamp, cooling and injector take turns, each on its own power line at the rim | the machines, and the last rivals | decide which line to overgrow first; a machine without power is gone for the run |

### Strange ground

A colony that has eaten two dishes would overrun a third one in a single run. So the gel of
every dish from the third on is strange ground: at first the colony keeps only a small share
of its growth there. Every level on the page of that dish gets it used to the ground, and the
web shows how far ("Used to this gel: 40%"). The page is therefore the way through the dish,
in any order the player likes. In the lab, whose page is short, half of it comes with the first
eleven runs: every run gets a little further, and luck decides less.

### Cold room

Three heat coils under the dish take turns, eight seconds each. Inside the warm circle the
colony grows at full speed, outside at about a third. Ice crystals creep in from the rim and
bury what they reach. Ice melts where a coil is warm and shatters within reach of a burst.
Tips can gnaw through it slowly. Tier by tier: no ice, first crystals, faster ice, smaller
circles, a second front.

### Bioreactor

The liquid turns around the middle, fastest halfway to the rim. Tips are carried along, so
does a spore in flight, and the food drifts in circles: a line of growth from the middle to
the rim catches everything that passes. New food drips in at the inlet. Swimmers are single
bacteria that ride the current, settle on the mat and graze a hole into it. One swipe across
a swimmer kills it, so does a burst or a spore that lands on it. On the last tier the pump
turns around every few seconds.

### Blood agar

The needle marks a spot on the colony, and after two seconds the virus is in. It jumps from
cell to cell through connected growth and twice as fast along veins; a sick cell dies after
two seconds. It weakens with distance. Here a cut closes with a scab: for four seconds
neither growth nor virus crosses it. Cutting around the sick part saves the rest, cutting
too much costs growth.

### The lab

The last dish stands on the bench among the machines that held the others: the UV lamp, the
cooling and the injector. They take turns (`LabShifts`): eight seconds of work, then a break of a
little over three in which the next one announces itself with a blinking socket, a growing arc on
the rim in its color and one line of text. So there is one thing to answer at a time. What the
lab drops comes only in the breaks, and the next machine waits until it is dealt with. A dead
machine drops out of the round, and with one left the breaks get longer. In its shift every
machine is about as strong as at home.

Each machine hangs on a power line at the rim. Growth that covers the socket for three seconds
eats through the line: the machine is dead for the rest of the run. Which one first depends on
the mutations and the fork sides the player brings.

### Ending

Consuming a dish plays the takeover: the colony grows over everything that is left, its vein
tree lights up from the first spore to the rim, fruiting bodies break out of the trunks one
after another and release their spores, and the name of the dish is stamped "consumed". Then
the summary, then a card that leads to the next dish. In the demo that card is a friendly
"wishlist the full game" and dish 2 stays closed.

Consuming the lab ends the game: the glass cracks, the colony runs over the rim, over the
bench and over the instruments of the screen, and the epilogue tells what the player became,
with the numbers of the whole campaign. After that every dish stays open to play again.

## Numbers of the slice

Measured with the campaign bot (`tools/balance_probe.gd`, `bot_and_balance_test.gd`):

| Play style (24 seeds, 0.6.0) | First mark (20%) in run | Runs to consume dish 1 | In 0.5.0 |
| --- | --- | --- | --- |
| passive: drops the spore and watches | 9.1 | never (stopped after 40) | 17.4 |
| novice: pulls half of the time, bursts now and then, never cuts | 3.6 | 16.4 | 13.5 |
| pulls and bursts, never prunes | 1.7 | 15.3 | 13.2 |
| careless: pulls, bursts and slashes blindly | 1.0 | 12.1 | 9.1 |
| active: pulls, bursts and prunes ripe growth | 1.0 | 10.2 | 8.1 |

The first run pays for a first purchase. Dish 2 takes the active bot another 7 runs.
With the shears alone a colony on an early tier covers almost three times as much as one
that is left alone, so the first cut a player tries on old growth is visibly worth it.

The whole game, runs per dish until it falls (means of 12 seeds, 6 for the last row,
0.9.0, 2026-12-23):

| Play style | 1 | 2 | 3 | 4 | 5 | 6 | All | Minutes inside runs |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| active | 10.2 | 6.1 | 10.1 | 8.0 | 5.2 | 7.3 | 46.8 | 32 |
| active, 0.8.0 | 10.2 | 6.3 | 10.8 | 6.9 | 8.0 | 7.1 | 49.2 | 34 |
| novice | 16.0 | 3.9 | 10.6 | 12.8 | 9.1 | 9.2 | 61.6 | 43 |
| novice, 0.8.0 | 16.2 | 3.8 | 10.7 | 12.5 | 9.8 | 8.3 | 61.2 | 42 |
| never prunes, 0.7.0 | 14.8 | 5.0 | 12.0 | 14.3 | 8.2 | 10.7 | 65.0 | 46 |

Somebody who only drops the spore never takes a dish. The lab used to spread most, 2 to 19
runs for the active bot, depending on what it could afford when it got there. Now it is 6 to 8.

The bot shops in no time. With about half a minute per run for the summary and the web, the
celebrations, and a person who needs a run or two more to understand each dish, that is an
estimate of about two hours. It has not been measured with people.

## Look and sound

Dark lab glass. Dish 1 is luminous teal, dish 2 acid lime on violet agar, dish 3
ice blue on deep blue, dish 4 cream in a turning teal broth, dish 5 cyan on blood red, dish 6
green on graphite. Every dish stands in a room of its own with two instruments that work:

| Dish | Bench and light | Instruments |
| --- | --- | --- |
| 1 | oak by a window, late sun | chart recorder that draws the coverage, burner |
| 2 | punched black steel, violet tubes | tubes that flare before a flash, dose meter |
| 3 | frosted steel, cold blue | copper coils, thermometer and ice gauge |
| 4 | rusty tread plate, warm lamp | feeding flask, pump that turns with the current |
| 5 | folded red cloth | pulse monitor that races with the virus, syringes |
| 6 | tiles with moss, green dusk | alarm beacon, fuse box with one switch per machine |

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
(both OFL). Motion respects the settings.

The picture stands still while a dish is played: chains, food, bursts, cuts, strains and the last
seconds never move it and never stop the time. A blow shows in the colony, as a ring of light that
runs outward through the mat. Only three moments move the dish, by one soft swing of at most 5
pixels at 1080p in 0.36 seconds: a dish is eaten, the last machine of the lab falls, the glass of
the last dish breaks. After a swing it rests for at least 6 seconds, whatever happens. A lost run
does not move it either, since that happens in every first run. Reduced motion or screen shake at 0
means no swing and no stop of time.

## Money

Premium on Steam with a free demo (feature tag `demo`). Free with one unlock on mobile.
No ads, no paid random rewards, no store calls in the slice.
