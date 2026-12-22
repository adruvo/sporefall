extends GdUnitTestSuite
## The end of every dish: a colony with everything it can grow, on the hardest tier. Leading
## it has to matter, and no side of a fork may be the right answer everywhere.

const SEEDS: int = 5


func test_a_late_colony_owns_every_node_and_one_side_of_each_fork() -> void:
	var levels: Dictionary[String, int] = LateRun.levels(DishDefs.DISH_LAB, {"cloud": 1})
	assert_bool(levels.has("cloud")).is_true()
	assert_bool(levels.has("mortar")).is_false()
	assert_bool(levels.has("runner")).is_true()
	assert_bool(levels.has("cushion")).is_false()
	assert_bool(LateRun.levels(0).has("melanin")).is_false()


func test_a_player_who_only_watches_loses_every_dish_that_an_active_one_takes() -> void:
	for dish: int in DishDefs.DISH_COUNT:
		var idle: PackedFloat32Array = LateRun.average(dish, {}, BotPlayer.Style.PASSIVE, SEEDS)
		var active: PackedFloat32Array = LateRun.average(dish, {}, BotPlayer.Style.ACTIVE, SEEDS)
		var note: String = "dish %d: idle %s, active %s" % [dish + 1, idle, active]
		print("balance: ", note)
		assert_float(idle[LateRun.Score.TAKEN]).override_failure_message(note).is_less_equal(0.2)
		assert_float(active[LateRun.Score.TAKEN]).override_failure_message(note).is_greater_equal(
			0.8
		)
		# Watching the clock run out never pays more than taking the dish.
		assert_float(active[LateRun.Score.BIOMASS]).override_failure_message(note).is_greater(
			idle[LateRun.Score.BIOMASS]
		)
		# The dish has to be held for a while, and it is no race against the last second.
		var seconds: float = active[LateRun.Score.SECONDS]
		assert_float(seconds).override_failure_message(note).is_between(20.0, 38.0)
		var stand: float = seconds - active[LateRun.Score.STAND]
		assert_float(stand).override_failure_message(note).is_between(6.0, 20.0)
