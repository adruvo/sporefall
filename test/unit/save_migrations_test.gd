extends GdUnitTestSuite


func _result(earned: int, coverage: float, consumed: bool = false) -> RunResult:
	var result: RunResult = RunResult.new()
	result.earned = earned
	result.coverage = coverage
	result.consumed = consumed
	return result


func test_defaults_are_current_version() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_bool(SaveMigrations.can_migrate(data)).is_true()
	assert_int(SaveProfile.biomass(data)).is_equal(0)
	assert_bool(SaveProfile.has_progress(data)).is_false()


func test_version_of_handles_json_numbers_and_garbage() -> void:
	assert_int(SaveMigrations.version_of({"version": 2.0})).is_equal(2)
	assert_int(SaveMigrations.version_of({"version": 2})).is_equal(2)
	assert_int(SaveMigrations.version_of({"version": 2.5})).is_equal(0)
	assert_int(SaveMigrations.version_of({"version": "3"})).is_equal(0)
	assert_int(SaveMigrations.version_of({})).is_equal(0)


func test_current_version_is_kept_and_missing_keys_filled() -> void:
	var source: Dictionary = {"version": 1, "biomass": 9, "records": {"chain": 4}, "extra": "kept"}
	var data: Dictionary = SaveMigrations.migrate(source)
	assert_int(SaveProfile.biomass(data)).is_equal(9)
	assert_int(SaveProfile.runs(data)).is_equal(0)
	assert_int(SaveProfile.record_chain(data)).is_equal(4)
	assert_int(SaveProfile.record_kills(data)).is_equal(0)
	assert_str(str(data["extra"])).is_equal("kept")
	assert_bool(data.has("mutations")).is_true()
	assert_bool(source.has("mutations")).is_false()


func test_unknown_versions_are_rejected() -> void:
	assert_dict(SaveMigrations.migrate({"version": 99})).is_empty()
	assert_dict(SaveMigrations.migrate({"version": 0})).is_empty()
	assert_dict(SaveMigrations.migrate({"biomass": 5})).is_empty()
	assert_bool(SaveMigrations.can_migrate({"version": 99})).is_false()


func test_profile_reads_from_broken_data() -> void:
	var broken: Dictionary = {
		"biomass": "many",
		"mutations": "nope",
		"dishes": [1, 2],
		"records": 5,
		"hints": {},
		"dish": 7,
		"ending_seen": "yes",
	}
	assert_int(SaveProfile.biomass(broken)).is_equal(0)
	assert_dict(SaveProfile.mutation_levels(broken)).is_empty()
	assert_int(SaveProfile.mutation_level(broken, "vigor")).is_equal(0)
	assert_int(SaveProfile.dish_runs(broken, 0)).is_equal(0)
	assert_float(SaveProfile.dish_best(broken, 0)).is_equal(0.0)
	assert_bool(SaveProfile.dish_consumed(broken, 0)).is_false()
	assert_int(SaveProfile.record_biomass(broken)).is_equal(0)
	assert_float(SaveProfile.record_coverage(broken)).is_equal(0.0)
	assert_bool(SaveProfile.hint_seen(broken, "x")).is_false()
	assert_int(SaveProfile.current_dish(broken)).is_equal(0)
	assert_bool(SaveProfile.ending_seen(broken)).is_false()
	assert_int(SaveProfile.total_biomass({})).is_equal(0)


func test_record_run_books_biomass_progress_and_records() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var first: RunResult = _result(50, 0.2)
	first.best_chain = 3
	first.colonies_killed = 1
	var beaten: PackedStringArray = SaveProfile.record_run(data, first)
	assert_array(Array(beaten)).contains_exactly_in_any_order(
		["biomass", "coverage", "chain", "kills"]
	)
	assert_int(SaveProfile.biomass(data)).is_equal(50)
	assert_int(SaveProfile.runs(data)).is_equal(1)
	assert_int(SaveProfile.dish_runs(data, 0)).is_equal(1)
	assert_float(SaveProfile.dish_best(data, 0)).is_equal_approx(0.2, 0.0001)
	var worse: PackedStringArray = SaveProfile.record_run(data, _result(20, 0.1))
	assert_array(Array(worse)).is_empty()
	assert_int(SaveProfile.biomass(data)).is_equal(70)
	assert_int(SaveProfile.total_biomass(data)).is_equal(70)
	assert_int(SaveProfile.record_biomass(data)).is_equal(50)
	assert_float(SaveProfile.dish_best(data, 0)).is_equal_approx(0.2, 0.0001)
	assert_bool(SaveProfile.has_progress(data)).is_true()
	SaveProfile.record_run(data, _result(-5, 0.0))
	assert_int(SaveProfile.biomass(data)).is_equal(70)


func test_consuming_a_dish_unlocks_the_next_one() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_int(SaveProfile.top_dish(data)).is_equal(0)
	SaveProfile.set_current_dish(data, 1)
	assert_int(SaveProfile.current_dish(data)).is_equal(0)
	SaveProfile.record_run(data, _result(300, 1.0, true))
	assert_bool(SaveProfile.dish_consumed(data, 0)).is_true()
	assert_int(SaveProfile.top_dish(data)).is_equal(1)
	SaveProfile.set_current_dish(data, 1)
	assert_int(SaveProfile.current_dish(data)).is_equal(1)
	var second: RunResult = _result(10, 1.0, true)
	second.dish = 1
	SaveProfile.record_run(data, second)
	assert_int(SaveProfile.top_dish(data)).is_equal(DishDefs.DISH_COLD)
	assert_int(SaveProfile.dish_runs(data, 1)).is_equal(1)
	for dish: int in range(2, DishDefs.DISH_COUNT):
		var later: RunResult = _result(10, 1.0, true)
		later.dish = dish
		SaveProfile.record_run(data, later)
	assert_int(SaveProfile.top_dish(data)).is_equal(DishDefs.DISH_LAB)


func test_a_finished_save_of_version_0_1_goes_on_in_the_third_dish() -> void:
	# Written by 0.1.0, where dish 2 was the last one.
	var text: String = (
		'{"version":1,"biomass":4100,"total_biomass":30000,"runs":21,"dish":1,'
		+ '"mutations":{"vigor":3,"pace":3,"fork":1,"mat":1,"melanin":2,"dark":1},'
		+ '"dishes":{"0":{"runs":11,"best":0.93,"consumed":true},'
		+ '"1":{"runs":10,"best":0.91,"consumed":true}},'
		+ '"records":{"biomass":1500,"coverage":0.93,"chain":31,"kills":6},'
		+ '"hints":["did_steer","did_burst","did_prune"],"ending_seen":true}'
	)
	var raw: Dictionary = JSON.parse_string(text)
	var data: Dictionary = SaveMigrations.migrate(raw)
	assert_int(SaveProfile.top_dish(data)).is_equal(DishDefs.DISH_COLD)
	assert_int(SaveProfile.current_dish(data)).is_equal(DishDefs.DISH_UV)
	assert_int(SaveProfile.mutation_level(data, "fork")).is_equal(1)
	assert_int(SaveProfile.mutation_count(data)).is_equal(11)
	assert_bool(SaveProfile.buy_mutation(data, MutationDefs.by_id("runner"))).is_true()
	assert_bool(SaveProfile.buy_mutation(data, MutationDefs.by_id("antifreeze"))).is_true()


func test_a_fork_is_bought_once_and_then_turned_for_free() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var runner: MutationDef = MutationDefs.by_id("runner")
	var cushion: MutationDef = MutationDefs.by_id("cushion")
	data["mutations"] = {"vigor": 1, "dense": 1, "mat": 1}
	data["biomass"] = 100000
	assert_bool(SaveProfile.turn_fork(data, runner)).is_false()
	assert_bool(SaveProfile.buy_mutation(data, runner)).is_true()
	var bank: int = SaveProfile.biomass(data)
	assert_bool(SaveProfile.buy_mutation(data, cushion)).is_false()
	assert_bool(SaveProfile.turn_fork(data, runner)).is_false()
	assert_bool(SaveProfile.turn_fork(data, cushion)).is_true()
	assert_int(SaveProfile.biomass(data)).is_equal(bank)
	assert_int(SaveProfile.mutation_level(data, "runner")).is_equal(0)
	assert_int(SaveProfile.mutation_level(data, "cushion")).is_equal(1)


func test_buying_a_mutation_spends_biomass_and_survives_json() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var vigor: MutationDef = MutationDefs.by_id("vigor")
	assert_bool(SaveProfile.buy_mutation(data, vigor)).is_false()
	data["biomass"] = 1000
	assert_bool(SaveProfile.buy_mutation(data, vigor)).is_true()
	assert_int(SaveProfile.mutation_level(data, "vigor")).is_equal(1)
	assert_int(SaveProfile.biomass(data)).is_equal(1000 - MutationRules.cost_of(vigor, 0))
	assert_bool(SaveProfile.buy_mutation(data, MutationDefs.by_id("pace"))).is_true()
	assert_bool(SaveProfile.buy_mutation(data, MutationDefs.by_id("chain"))).is_false()
	assert_int(SaveProfile.mutation_count(data)).is_equal(2)
	var text: String = JSON.stringify(data)
	var back: Dictionary = JSON.parse_string(text)
	assert_int(SaveProfile.mutation_level(back, "pace")).is_equal(1)
	assert_dict(SaveProfile.mutation_levels(back)).is_equal({"vigor": 1, "pace": 1})


func test_a_save_from_before_the_challenges_starts_with_none() -> void:
	var text: String = FileAccess.get_file_as_string("res://test/fixtures/saves/v1.json")
	var old: Dictionary = JSON.parse_string(text)
	var data: Dictionary = SaveMigrations.migrate(old)
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_int(SaveProfile.biomass(data)).is_equal(140)
	assert_int(SaveProfile.mutation_level(data, "vigor")).is_equal(2)
	assert_int(SaveProfile.dish_runs(data, 0)).is_equal(6)
	assert_int(SaveProfile.dish_feats(data, 0)).is_equal(0)


func test_version_two_keeps_its_challenges() -> void:
	var text: String = FileAccess.get_file_as_string("res://test/fixtures/saves/v2.json")
	var saved: Dictionary = JSON.parse_string(text)
	var data: Dictionary = SaveMigrations.migrate(saved)
	assert_int(SaveProfile.dish_feats(data, 0)).is_equal(0b101)
	assert_int(SaveProfile.dish_feats(data, 1)).is_equal(0)
	assert_int(SaveProfile.top_dish(data)).is_equal(DishDefs.DISH_UV)


func test_hints_and_ending_flags() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_bool(SaveProfile.mark_hint(data, "did_steer")).is_true()
	assert_bool(SaveProfile.mark_hint(data, "did_steer")).is_false()
	assert_bool(SaveProfile.hint_seen(data, "did_steer")).is_true()
	assert_bool(SaveProfile.ending_seen(data)).is_false()
	SaveProfile.set_ending_seen(data)
	assert_bool(SaveProfile.ending_seen(data)).is_true()


func test_a_save_from_before_the_last_stand_keeps_everything() -> void:
	var owned: Dictionary = {}
	for def: MutationDef in MutationDefs.all():
		if not (def.is_fork() and owned.has(def.other_side)):
			owned[def.id] = float(def.max_level)
	var old: Dictionary = {
		"version": 2.0,
		"biomass": 777.0,
		"mutations": owned,
		"dish": 5.0,
		"dishes":
		{
			"0": {"runs": 11.0, "best": 1.0, "consumed": true, "feats": 7.0},
			"5": {"runs": 1.0, "best": 0.5, "consumed": false, "feats": 1.0},
		},
	}
	var data: Dictionary = SaveMigrations.migrate(old)
	assert_int(SaveProfile.biomass(data)).is_equal(777)
	assert_int(SaveProfile.mutation_count(data)).is_equal(SaveProfile.mutation_count(old))
	assert_int(SaveProfile.dish_feats(data, 0)).is_equal(7)
	assert_bool(SaveProfile.dish_consumed(data, 0)).is_true()
	assert_int(SaveProfile.dish_runs(data, 5)).is_equal(1)
	var params: RunParams = MutationRules.params(
		SaveProfile.mutation_levels(data), SaveProfile.practice_by_dish(data)
	)
	assert_bool(params.rule_mortar).is_true()
	assert_bool(params.rule_store).is_true()
	# Its colony was used to the lab and stays so. A new one still has to get there.
	assert_float(params.adapted[DishDefs.DISH_LAB]).is_equal_approx(1.0, 0.001)
	var fresh: RunParams = MutationRules.params(SaveProfile.mutation_levels(data))
	assert_float(fresh.adapted[DishDefs.DISH_LAB]).is_equal_approx(0.5, 0.001)
