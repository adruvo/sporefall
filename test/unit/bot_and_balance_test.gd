extends GdUnitTestSuite
## The bot stands in for a player: it proves a run can be played with the three verbs
## and that the economy of the slice stays inside sane bounds over many seeds.

const SEEDS: int = 8


func test_bot_drops_steers_and_bursts() -> void:
	var sim: DishSim = DishSim.new(DishDefs.spec(0, 2), RunParams.new(), SimRng.new(3))
	var bot: BotPlayer = BotPlayer.new(SimRng.new(3))
	var spot: Vector2 = bot.choose_drop(sim)
	assert_bool(sim.can_drop(spot.x, spot.y)).is_true()
	bot.act(sim)
	assert_int(sim.phase).is_equal(DishSim.Phase.RUNNING)
	var steered: int = 0
	while sim.phase != DishSim.Phase.ENDED:
		bot.act(sim)
		if bot.steering:
			steered += 1
		sim.step()
		sim.events.clear()
	assert_int(steered).is_greater(100)
	assert_int(sim.nutrients_eaten).is_greater(2)
	assert_bool(DishGrid.inside_dish(bot.target.x, bot.target.y)).is_true()
	bot.act(sim)
	bot.aim(sim)


func test_bot_bursts_when_it_has_a_dense_patch() -> void:
	var total: int = 0
	for seed_value: int in 4:
		var levels: Dictionary[String, int] = {"mat": 3, "vigor": 3}
		var sim: DishSim = DishSim.new(
			DishDefs.spec(0, 1), MutationRules.params(levels), SimRng.new(seed_value)
		)
		var bot: BotPlayer = BotPlayer.new(SimRng.new(seed_value))
		while sim.phase != DishSim.Phase.ENDED:
			bot.act(sim)
			sim.step()
			sim.events.clear()
		total += sim.bursts
	assert_int(total).is_greater(0)


func test_first_run_gives_a_reward_worth_spending() -> void:
	var cheapest: int = 1 << 30
	for def: MutationDef in MutationDefs.all():
		if MutationRules.is_reachable(def, {}):
			cheapest = mini(cheapest, MutationRules.cost_of(def, 0))
	for seed_value: int in SEEDS:
		var bot: CampaignBot = CampaignBot.new(seed_value)
		var data: Dictionary = SaveMigrations.defaults()
		var result: RunResult = bot.play_run(data)
		assert_int(result.earned).override_failure_message("seed %d" % seed_value).is_between(
			cheapest, 200
		)
		assert_float(result.coverage).is_between(0.05, 0.35)
		assert_bool(result.consumed).is_false()
		assert_int(bot.spend(data)).is_greater_equal(1)
		assert_int(SaveProfile.mutation_count(data)).is_greater_equal(1)


func test_dish_one_takes_a_slice_worth_of_runs() -> void:
	var counts: PackedInt32Array = PackedInt32Array()
	for seed_value: int in SEEDS:
		var bot: CampaignBot = CampaignBot.new(seed_value + 100)
		var data: Dictionary = SaveMigrations.defaults()
		var done: bool = bot.play_until_consumed(data, DishDefs.DISH_AGAR, 30)
		assert_bool(done).override_failure_message("\n".join(bot.log_lines)).is_true()
		var runs: int = bot.consumed_on_run[DishDefs.DISH_AGAR]
		counts.append(runs)
		assert_int(runs).override_failure_message("seed %d: %d" % [seed_value, runs]).is_between(
			9, 22
		)
		assert_int(bot.log_lines.size()).is_equal(bot.runs_played)
		# Income grows over the campaign: the late runs pay far more than the first ones.
		var early: int = bot.earned_per_run[0] + bot.earned_per_run[1]
		var late: int = bot.earned_per_run[runs - 1] + bot.earned_per_run[runs - 2]
		assert_int(late).is_greater(early * 3)
		assert_float(bot.coverage_per_run[runs - 1]).is_greater_equal(0.9)
		# No dead stretch: the bot can buy something at least every third run.
		assert_int(SaveProfile.mutation_count(data)).is_greater(runs)
		assert_int(SaveProfile.top_dish(data)).is_equal(DishDefs.DISH_UV)
	print("balance: runs to consume dish 1 per seed = ", counts)


func test_dish_two_is_harder_and_still_playable() -> void:
	var bot: CampaignBot = CampaignBot.new(900)
	var data: Dictionary = SaveMigrations.defaults()
	assert_bool(bot.play_until_consumed(data, DishDefs.DISH_AGAR, 30)).is_true()
	SaveProfile.set_current_dish(data, DishDefs.DISH_UV)
	# The lamp holds back a colony that just ate dish 1 without the dish 2 mutations.
	var result: RunResult = bot.play_run(data)
	assert_int(result.dish).is_equal(DishDefs.DISH_UV)
	assert_bool(result.consumed).is_false()
	assert_float(result.coverage).is_between(0.1, 0.89)
	assert_int(result.earned).is_greater(50)
	# With melanin and the dark rule bought it falls within a few more runs.
	bot.spend(data)
	assert_bool(bot.play_until_consumed(data, DishDefs.DISH_UV, 8)).is_true()
	assert_int(SaveProfile.mutation_level(data, "melanin")).is_greater(0)


func test_campaign_is_deterministic() -> void:
	var totals: Array[int] = []
	for attempt: int in 2:
		var bot: CampaignBot = CampaignBot.new(42)
		var data: Dictionary = SaveMigrations.defaults()
		for run: int in 4:
			bot.play_run(data)
			bot.spend(data)
		totals.append(SaveProfile.total_biomass(data) * 1000 + SaveProfile.mutation_count(data))
	assert_int(totals[0]).is_equal(totals[1])
