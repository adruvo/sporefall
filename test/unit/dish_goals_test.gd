extends GdUnitTestSuite
## The marks on the rim: what is next, what was passed and what it pays.


func test_next_goal_is_the_first_one_above_the_best() -> void:
	assert_float(DishGoals.next_after(0.0)).is_equal_approx(DishGoals.STEPS[0], 0.001)
	assert_float(DishGoals.next_after(DishGoals.STEPS[0])).is_equal_approx(
		DishGoals.STEPS[1], 0.001
	)
	assert_float(DishGoals.next_after(1.0)).is_equal_approx(0.9, 0.001)


func test_last_goal_is_the_one_that_consumes_every_dish() -> void:
	var last: float = DishGoals.STEPS[DishGoals.STEPS.size() - 1]
	for dish: int in DishDefs.DISH_COUNT:
		assert_float(DishDefs.spec(dish, 0).goal).is_equal_approx(last, 0.001)


func test_passed_gives_the_highest_new_mark_only_once() -> void:
	assert_float(DishGoals.passed(0.0, DishGoals.STEPS[0] - 0.01)).is_equal(0.0)
	assert_float(DishGoals.passed(0.0, 0.55)).is_equal_approx(DishGoals.STEPS[1], 0.001)
	assert_float(DishGoals.passed(0.55, 0.56)).is_equal(0.0)


func test_a_run_pays_every_mark_it_passes_and_only_the_first_time() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var result: RunResult = RunResult.new()
	result.earned = 10
	result.coverage = 0.55
	SaveProfile.record_run(data, result)
	var reward: int = DishGoals.REWARDS[0] + DishGoals.REWARDS[1]
	assert_int(result.goal_reward).is_equal(reward)
	assert_float(result.best_before).is_equal(0.0)
	assert_int(SaveProfile.biomass(data)).is_equal(10 + reward)
	SaveProfile.record_run(data, result)
	assert_int(result.goal_reward).is_equal(0)
	assert_float(result.goal_reached).is_equal(0.0)
	assert_int(SaveProfile.biomass(data)).is_equal(20 + reward)
