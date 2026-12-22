extends GdUnitTestSuite
## Goals beyond coverage, words that follow a number, and the small pictures that explain.


func test_every_dish_asks_for_its_trick_a_catch_and_time_to_spare() -> void:
	var tricks: Array[Feats.Kind] = []
	for dish: int in DishDefs.DISH_COUNT:
		var trick: Feats.Kind = Feats.kind(dish, 0)
		assert_bool(tricks.has(trick)).is_false()
		tricks.append(trick)
		assert_int(Feats.kind(dish, 1)).is_equal(Feats.Kind.CATCH)
		assert_int(Feats.kind(dish, 2)).is_equal(Feats.Kind.SPARE)
		assert_int(Feats.reward(dish)).is_greater(0)
		for index: int in Feats.PER_DISH:
			assert_int(Feats.needed(dish, index)).is_greater(0)


func test_a_challenge_is_paid_once() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	var result: RunResult = RunResult.new()
	result.earned = 10
	result.feats = 0b101
	SaveProfile.record_run(data, result)
	assert_int(result.new_feats).is_equal(0b101)
	assert_int(result.feat_reward).is_equal(2 * Feats.reward(0))
	assert_int(SaveProfile.dish_feats(data, 0)).is_equal(0b101)
	var again: RunResult = RunResult.new()
	again.feats = 0b111
	SaveProfile.record_run(data, again)
	assert_int(again.new_feats).is_equal(0b010)
	assert_int(again.feat_reward).is_equal(Feats.reward(0))


func test_a_run_counts_toward_its_challenges_and_no_further() -> void:
	var sim: DishSim = DishSim.new(DishDefs.spec(0, 4), RunParams.new(), SimRng.new(2))
	assert_int(Feats.done_in(sim)).is_equal(0)
	sim.colonies_killed = 40
	assert_int(Feats.progress(sim, 0)).is_equal(Feats.needed(0, 0))
	assert_int(Feats.done_in(sim)).is_equal(0b001)


func test_plural_forms_of_both_languages() -> void:
	assert_str(Counted.form(1, "en")).is_equal("ONE")
	assert_str(Counted.form(2, "en")).is_equal("MANY")
	assert_str(Counted.form(0, "sk")).is_equal("MANY")
	assert_str(Counted.form(1, "sk_SK")).is_equal("ONE")
	assert_str(Counted.form(4, "sk")).is_equal("FEW")
	assert_str(Counted.form(5, "sk")).is_equal("MANY")
	assert_str(Counted.form(22, "sk")).is_equal("MANY")
	var before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("sk")
	assert_str(Counted.text("COUNT_RUNS", 1)).is_equal("1 beh")
	assert_str(Counted.text("COUNT_RUNS", 3)).is_equal("3 behy")
	assert_str(Counted.text("COUNT_RUNS", 12)).is_equal("12 behov")
	TranslationServer.set_locale("en")
	assert_str(Counted.text("COUNT_RUNS", 1)).is_equal("1 run")
	TranslationServer.set_locale(before)


func test_every_counted_text_has_all_three_forms() -> void:
	var file: FileAccess = FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	var keys: Dictionary[String, bool] = {}
	while not file.eof_reached():
		keys[file.get_csv_line()[0]] = true
	var checked: int = 0
	for key: String in keys:
		if key.ends_with("_FEW"):
			checked += 1
			assert_bool(keys.has(key.trim_suffix("_FEW") + "_ONE")).is_true()
			assert_bool(keys.has(key.trim_suffix("_FEW") + "_MANY")).is_true()
	assert_int(checked).is_greater(2)


func test_every_mutation_and_every_sealed_page_has_a_moving_picture() -> void:
	var movie: MutationMovie = auto_free(MutationMovie.new())
	for def: MutationDef in MutationDefs.all():
		movie.id = def.id
		assert_bool(MutationMovie.SCENES.has(def.id)).override_failure_message(def.id).is_true()
		assert_bool(movie.has_method("_scene_" + movie.scene())).is_true()
	for page: int in DishDefs.DISH_COUNT:
		assert_bool(movie.has_method("_scene_" + MutationMovie.DANGERS[page])).is_true()


func test_instruments_leave_the_pointer_alone() -> void:
	var machines: LabMachines = auto_free(LabMachines.new())
	add_child(machines)
	machines.show_for(DishDefs.DISH_COLD, Vector2(900.0, 500.0), 400.0)
	assert_int(machines.dish).is_equal(DishDefs.DISH_COLD)
	assert_int(machines.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_simple_graphics_draw_with_their_own_build_of_the_shader() -> void:
	var shader: Shader = load("res://src/game/dish.gdshader")
	var before: bool = Juice.simple_effects
	Juice.simple_effects = false
	assert_object(ShaderVariant.current(shader)).is_same(shader)
	Juice.simple_effects = true
	var simple: Shader = ShaderVariant.current(shader)
	assert_object(simple).is_not_same(shader)
	assert_object(ShaderVariant.simple(shader)).is_same(simple)
	assert_str(simple.code).contains("#define SIMPLE")
	Juice.simple_effects = before
