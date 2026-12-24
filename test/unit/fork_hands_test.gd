extends GdUnitTestSuite
## Every side of a fork is made for a hand: a way to play. The same side is the better one for
## the player who plays like that and the worse one for the other. Measured with
## tools/late_probe.gd -- --hands.

const SEEDS: int = 6
const WIDE_SEEDS: int = 4
const GROWTH: Array[String] = ["runner", "cushion"]
## Side, the hand it is made for, and a dish in which that shows.
const HANDS: Array[Array] = [
	["runner", BotPlayer.Style.PULLER, DishDefs.DISH_LAB],
	["cushion", BotPlayer.Style.CUTTER, DishDefs.DISH_UV],
	["glutton", BotPlayer.Style.PULLER, DishDefs.DISH_LAB],
	["cloud", BotPlayer.Style.BURSTER, DishDefs.DISH_REACTOR],
	["mortar", BotPlayer.Style.AIMER, DishDefs.DISH_UV],
	["parasite", BotPlayer.Style.ACTIVE, DishDefs.DISH_COLD],
	["fortress", BotPlayer.Style.HEEDLESS, DishDefs.DISH_BLOOD],
	["shepherd", BotPlayer.Style.PULLER, DishDefs.DISH_UV],
	["reaper", BotPlayer.Style.CUTTER, DishDefs.DISH_UV],
]


func test_every_side_wins_in_the_hand_it_is_made_for() -> void:
	for row: Array in HANDS:
		var side: String = row[0]
		var hand: BotPlayer.Style = row[1]
		var dish: int = row[2]
		var other: String = MutationDefs.by_id(side).other_side
		var mine: float = _score(side, hand, dish)[LateRun.Score.SECONDS]
		var theirs: float = _score(other, hand, dish, WIDE_SEEDS)[LateRun.Score.SECONDS]
		var note: String = (
			"%s in dish %d: %s %.1f, %s %.1f"
			% [BotPlayer.Style.keys()[hand], dish + 1, side, mine, other, theirs]
		)
		print("balance: ", note)
		assert_float(mine).override_failure_message(note).is_less(theirs - 0.5)


func test_the_growth_fork_follows_the_hand_over_the_whole_game() -> void:
	# One dish can flatter a side, so the mean of all six counts here.
	for row: Array in [["runner", BotPlayer.Style.PULLER], ["cushion", BotPlayer.Style.CUTTER]]:
		var side: String = row[0]
		var hand: BotPlayer.Style = row[1]
		var other: String = MutationDefs.by_id(side).other_side
		var ahead: float = 0.0
		for dish: int in DishDefs.DISH_COUNT:
			ahead += _score(other, hand, dish, WIDE_SEEDS)[LateRun.Score.SECONDS]
			ahead -= _score(side, hand, dish, WIDE_SEEDS)[LateRun.Score.SECONDS]
		ahead /= float(DishDefs.DISH_COUNT)
		var note: String = "%s is %.1f s faster over six dishes" % [side, ahead]
		print("balance: ", note)
		assert_float(ahead).override_failure_message(note).is_greater(0.5)


func test_the_spore_fork_follows_the_hand_over_the_whole_game() -> void:
	# Whoever taps in a rhythm is made for the cloud, whoever waits for a target for the mortar.
	for row: Array in [["cloud", BotPlayer.Style.BURSTER], ["mortar", BotPlayer.Style.AIMER]]:
		var side: String = row[0]
		var hand: BotPlayer.Style = row[1]
		var other: String = MutationDefs.by_id(side).other_side
		var ahead: float = 0.0
		for dish: int in DishDefs.DISH_COUNT:
			ahead += _score(other, hand, dish, WIDE_SEEDS)[LateRun.Score.SECONDS]
			ahead -= _score(side, hand, dish, WIDE_SEEDS)[LateRun.Score.SECONDS]
		ahead /= float(DishDefs.DISH_COUNT)
		var note: String = "%s is %.1f s faster over six dishes" % [side, ahead]
		print("balance: ", note)
		assert_float(ahead).override_failure_message(note).is_greater(0.5)


func test_the_rhythm_of_a_cloud_and_the_aim_of_a_mortar() -> void:
	var tempo: BurstTempo = BurstTempo.new()
	assert_float(tempo.share(0, RunParams.new())).is_equal(1.0)
	var cloud: RunParams = MutationRules.params({"cloud": 1})
	assert_float(tempo.share(0, cloud)).is_equal(BurstTempo.FLAT)
	tempo.burst(0, cloud, false)
	assert_float(tempo.share(1, cloud)).is_equal(BurstTempo.FLAT)
	tempo.burst(20, cloud, false)
	assert_float(tempo.share(19 + cloud.breath_ticks, cloud)).is_equal(BurstTempo.BREATH)
	assert_float(tempo.share(20 + cloud.breath_ticks, cloud)).is_equal(BurstTempo.FLAT)
	var mortar: RunParams = MutationRules.params({"mortar": 1})
	var gun: BurstTempo = BurstTempo.new()
	gun.burst(10, mortar, false)
	gun.landed(20, false)
	assert_bool(gun.is_tired(21)).is_true()
	assert_float(gun.share(21, mortar)).is_equal(BurstTempo.TIRED)
	gun.landed(30, true)
	assert_float(gun.share(31, mortar)).is_equal(BurstTempo.STRUCK)
	assert_bool(gun.is_quick(31)).is_true()
	# A burst that hit something itself is never a miss.
	var paid: BurstTempo = BurstTempo.new()
	paid.burst(10, mortar, true)
	paid.landed(20, false)
	assert_float(paid.share(21, mortar)).is_equal(1.0)


func test_the_hoarder_pays_a_player_who_bursts() -> void:
	var hand: BotPlayer.Style = BotPlayer.Style.BURSTER
	var hoarder: PackedFloat32Array = _score("hoarder", hand, DishDefs.DISH_COLD)
	var glutton: PackedFloat32Array = _score("glutton", hand, DishDefs.DISH_COLD)
	assert_float(hoarder[LateRun.Score.BIOMASS]).is_greater(glutton[LateRun.Score.BIOMASS] * 1.6)


func test_the_wrong_hand_costs_seconds() -> void:
	# Pulling a reaper and only cutting with a runner: both sides are worse than the other one.
	var pulled: BotPlayer.Style = BotPlayer.Style.PULLER
	assert_float(_score("reaper", pulled, DishDefs.DISH_UV)[LateRun.Score.SECONDS]).is_greater(
		_score("shepherd", pulled, DishDefs.DISH_UV)[LateRun.Score.SECONDS] + 2.0
	)
	var cut: BotPlayer.Style = BotPlayer.Style.CUTTER
	assert_float(_score("runner", cut, DishDefs.DISH_UV)[LateRun.Score.SECONDS]).is_greater(
		_score("cushion", cut, DishDefs.DISH_UV)[LateRun.Score.SECONDS] + 2.0
	)


func test_a_mortar_that_hits_reloads_quickly() -> void:
	var params: RunParams = MutationRules.params({"mortar": 1})
	assert_int(params.cooldown_after(3)).is_less(params.cooldown_after(0))
	var plain: RunParams = MutationRules.params({"cloud": 1})
	assert_int(plain.cooldown_after(3)).is_equal(plain.cooldown_after(0))


func test_a_glutton_only_surges_on_food_it_was_pulled_to() -> void:
	for pulls: bool in [true, false]:
		var sim: DishSim = DishSim.new(
			DishDefs.spec(DishDefs.DISH_AGAR, 0),
			MutationRules.params({"glutton": 1}),
			SimRng.new(5)
		)
		var spot: Vector2 = BotPlayer.new(SimRng.new(1)).choose_drop(sim)
		sim.drop_spore(spot.x, spot.y)
		var food: Vector2 = spot
		var near: float = INF
		for node: int in sim.content.node_count():
			var at: Vector2 = Vector2(sim.content.node_x[node], sim.content.node_y[node])
			if at.distance_to(spot) < near:
				near = at.distance_to(spot)
				food = at
		var rushed: bool = false
		for tick: int in 240:
			sim.set_steer(pulls, food.x, food.y)
			sim.step()
			rushed = rushed or sim.pruner.rush > 0.0
		assert_bool(rushed).is_equal(pulls)


## Whoever never pulls has no use for the runner that a grown colony starts with, so these hands
## wear the cushion under the side that is asked about.
func _score(
	side: String, hand: BotPlayer.Style, dish: int, seeds: int = SEEDS
) -> PackedFloat32Array:
	var wish: Dictionary[String, int] = {side: 1}
	if hand in [BotPlayer.Style.CUTTER, BotPlayer.Style.BURSTER] and side not in GROWTH:
		wish["cushion"] = 1
	return LateRun.average(dish, wish, hand, seeds)
