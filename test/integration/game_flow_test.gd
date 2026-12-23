extends GdUnitTestSuite
## Plays the real game scene: drop, steer, cut, burst, pause, summary, mutation web, ending.

const GAME: String = "res://src/game/game.tscn"
const C: float = DishGrid.CENTER

var _dir: String
var _entitlements: Entitlements


func before() -> void:
	_dir = create_temp_dir("game_flow")
	_entitlements = Platform.entitlements
	DevTools.force_automated = true


func before_test() -> void:
	var settings_path: String = _dir.path_join("settings.cfg")
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)
	Settings.use_path(settings_path)
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	var save_path: String = _dir.path_join("save.json")
	SaveStore.new(save_path).delete_all()
	Save.use_path(save_path)
	Save.data = SaveMigrations.defaults()
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)
	Platform.entitlements = _entitlements


func after_test() -> void:
	get_tree().paused = false


func after() -> void:
	Platform.entitlements = _entitlements
	Settings.set_reduced_motion(false)
	DevTools.force_automated = false
	Save.data = SaveMigrations.defaults()


func _start(runner: GdUnitSceneRunner) -> Game:
	await runner.simulate_frames(3)
	var game: Game = runner.scene()
	return game


func _action(runner: GdUnitSceneRunner, action: StringName, pressed: bool = true) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _mouse(runner: GdUnitSceneRunner, game: Game, grid: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = get_tree().root.get_final_transform() * game.grid_to_screen(grid)
	event.global_position = event.position
	Input.parse_input_event(event)
	await runner.await_input_processed()
	await runner.simulate_frames(1)


func _press(runner: GdUnitSceneRunner, button: Button) -> void:
	button.pressed.emit()
	await runner.simulate_frames(3)


func _demo_entitlements() -> Entitlements:
	return Entitlements.new(
		Platform.backend, Platform.iap, Entitlements.Model.PREMIUM, true, {}, "unlock"
	)


func _end_run_soon(game: Game) -> void:
	game.sim().ticks_left = 3


func test_scene_starts_ready_with_a_hint() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	assert_int(game.mode()).is_equal(Game.Mode.READY)
	assert_int(game.sim().phase).is_equal(DishSim.Phase.READY)
	var hud: GameHud = runner.find_child("Hud", true, false)
	assert_str(hud.hint_key()).is_equal("HINT_DROP")
	assert_object(game.dish_view().sim).is_same(game.sim())
	var middle: Vector2 = game.grid_to_screen(Vector2(C, C))
	assert_float(middle.x).is_equal_approx(get_viewport().get_visible_rect().size.x * 0.5, 40.0)


func test_mouse_click_drops_the_spore_and_the_run_plays() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _mouse(runner, game, Vector2(C + 10.0, C), true)
	await _mouse(runner, game, Vector2(C + 10.0, C), false)
	assert_int(game.mode()).is_equal(Game.Mode.RUNNING)
	assert_int(game.sim().tip_count).is_greater_equal(DishSim.START_TIPS)
	await runner.simulate_frames(40)
	assert_int(game.sim().ticks).is_greater(5)
	assert_int(game.sim().grid.mycelium_cells).is_greater(10)


func test_click_outside_the_dish_does_not_drop() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _mouse(runner, game, Vector2(C + 120.0, C + 120.0), true)
	await _mouse(runner, game, Vector2(C + 120.0, C + 120.0), false)
	assert_int(game.mode()).is_equal(Game.Mode.READY)


func test_keyboard_drops_holds_to_steer_and_cuts() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	assert_int(game.mode()).is_equal(Game.Mode.RUNNING)
	await _action(runner, &"action_primary")
	await runner.simulate_frames(20)
	assert_bool(game.sim().is_steering()).is_true()
	await _action(runner, &"action_primary", false)
	await runner.simulate_frames(3)
	assert_bool(game.sim().is_steering()).is_false()
	# Hold the cut key and move the cursor across the colony.
	await _action(runner, &"action_secondary")
	Input.action_press(&"move_right")
	await runner.simulate_frames(25)
	Input.action_release(&"move_right")
	await _action(runner, &"action_secondary", false)
	assert_int(game.sim().cells_pruned).is_greater(0)


func test_tap_on_dense_growth_bursts() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	for cell: int in game.sim().grid.cells_in_circle(C, C, 9.0):
		game.sim().grid.set_mycelium(cell, 0, 0)
	await _mouse(runner, game, Vector2(C, C), true)
	await _mouse(runner, game, Vector2(C, C), false)
	await runner.simulate_frames(3)
	assert_int(game.sim().bursts).is_equal(1)
	assert_bool(SaveProfile.hint_seen(Save.data, "did_burst")).is_true()


func test_leaving_the_app_opens_a_visible_pause_menu_and_back_closes_it() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	DevTools.force_automated = false
	# The way the engine sends it: to the whole tree, which is locked meanwhile.
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await runner.simulate_frames(4)
	DevTools.force_automated = true
	assert_bool(game.is_pause_open()).is_true()
	assert_object(runner.find_child("PauseMenu", true, false)).is_not_null()
	Mobile.press_back()
	await runner.simulate_frames(3)
	assert_bool(game.is_pause_open()).is_false()
	assert_bool(get_tree().paused).is_false()


func test_pause_stops_the_run_and_resume_continues() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	await _action(runner, &"pause")
	assert_bool(game.is_pause_open()).is_true()
	assert_bool(get_tree().paused).is_true()
	var ticks: int = game.sim().ticks
	await runner.simulate_frames(10)
	assert_int(game.sim().ticks).is_equal(ticks)
	var pause: PauseMenu = runner.find_child("PauseMenu", true, false)
	await _press(runner, pause.resume_button())
	assert_bool(get_tree().paused).is_false()
	assert_bool(game.is_pause_open()).is_false()
	await runner.simulate_frames(10)
	assert_int(game.sim().ticks).is_greater(ticks)


func test_time_up_shows_summary_books_biomass_and_opens_the_web() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	game.sim().biomass = 500.0
	_end_run_soon(game)
	await runner.simulate_frames(10)
	await await_millis(900)
	await runner.simulate_frames(3)
	var summary: RunSummary = runner.find_child("RunSummary", true, false)
	assert_object(summary).is_not_null()
	assert_int(SaveProfile.biomass(Save.data)).is_equal(500)
	assert_int(SaveProfile.runs(Save.data)).is_equal(1)
	assert_bool(FileAccess.file_exists(_dir.path_join("save.json"))).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(summary.primary_button())
	await _press(runner, summary.primary_button())
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	assert_object(web).is_not_null()
	assert_int(web.node_for("vigor").state).is_equal(MutationNode.State.AFFORDABLE)
	assert_int(web.node_for("pace").state).is_less(MutationNode.State.TOO_EXPENSIVE)
	assert_bool(web.buy(MutationDefs.by_id("pace"))).is_false()
	assert_bool(web.buy(MutationDefs.by_id("vigor"))).is_true()
	assert_int(SaveProfile.mutation_level(Save.data, "vigor")).is_equal(1)
	assert_int(SaveProfile.biomass(Save.data)).is_less(500)
	await runner.simulate_frames(2)
	assert_int(web.node_for("pace").state).is_greater_equal(MutationNode.State.TOO_EXPENSIVE)
	await _press(runner, web.grow_button())
	await runner.simulate_frames(3)
	assert_int(game.mode()).is_equal(Game.Mode.READY)
	assert_float(game.sim().params.tip_life).is_greater(RunParams.new().tip_life)
	var stored: Dictionary = SaveStore.new(_dir.path_join("save.json")).load_data()
	assert_int(SaveProfile.mutation_level(stored, "vigor")).is_equal(1)


func test_grow_again_starts_a_fresh_run() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	var first: DishSim = game.sim()
	_end_run_soon(game)
	await runner.simulate_frames(10)
	await await_millis(900)
	await runner.simulate_frames(3)
	var again: Button = runner.find_child("Again", true, false)
	await _press(runner, again)
	assert_int(game.mode()).is_equal(Game.Mode.READY)
	assert_object(game.sim()).is_not_same(first)
	assert_object(runner.find_child("RunSummary", true, false)).is_null()


func _consume(runner: GdUnitSceneRunner, game: Game) -> void:
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	for cell: int in DishGrid.CELLS:
		game.sim().grid.set_mycelium(cell, 0, 0)
	# On the last second there is nothing left to hold.
	game.sim().ticks_left = 2
	await runner.simulate_frames(5)
	assert_int(game.mode()).is_equal(Game.Mode.TAKEOVER)
	await await_millis(int(Game.TAKEOVER_SECONDS * 1000.0) + 500)
	await runner.simulate_frames(3)
	# The eaten dish is the player's until they go on.
	assert_bool(game.is_lingering()).is_true()
	assert_object(runner.find_child("RunSummary", true, false)).is_null()
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	await runner.simulate_frames(3)


func test_consuming_dish_one_ends_the_slice_and_unlocks_dish_two() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _consume(runner, game)
	assert_bool(SaveProfile.dish_consumed(Save.data, 0)).is_true()
	var summary: RunSummary = runner.find_child("RunSummary", true, false)
	await _press(runner, summary.primary_button())
	var ending: EndScreen = runner.find_child("EndScreen", true, false)
	assert_object(ending).is_not_null()
	assert_bool(SaveProfile.ending_seen(Save.data)).is_true()
	assert_str(String(ending.primary_button().name)).is_equal("NextDish")
	await _press(runner, ending.primary_button())
	assert_int(SaveProfile.current_dish(Save.data)).is_equal(DishDefs.DISH_UV)
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	assert_int(SaveProfile.top_dish(Save.data)).is_equal(DishDefs.DISH_UV)
	web.close()
	await runner.simulate_frames(3)
	assert_int(game.sim().spec.dish).is_equal(DishDefs.DISH_UV)
	assert_float(game.sim().chamber.width).is_greater(0.0)


func _late_save(dish: int) -> void:
	var dishes: Dictionary = {}
	for before_dish: int in dish:
		dishes[str(before_dish)] = {"runs": 9, "best": 1.0, "consumed": true}
	Save.data["dishes"] = dishes
	Save.data["biomass"] = 100000
	Save.data["mutations"] = {"vigor": 1, "dense": 1, "mat": 1}
	SaveProfile.set_current_dish(Save.data, dish)


func test_the_last_dish_ends_with_the_epilogue_and_its_credits() -> void:
	_late_save(DishDefs.DISH_LAB)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	assert_int(game.sim().spec.dish).is_equal(DishDefs.DISH_LAB)
	await _consume(runner, game)
	var summary: RunSummary = runner.find_child("RunSummary", true, false)
	await _press(runner, summary.primary_button())
	assert_object(runner.find_child("Overrun", true, false)).is_not_null()
	var ending: EndScreen = runner.find_child("EndScreen", true, false)
	assert_str(String(ending.primary_button().name)).is_equal("Credits")
	await _press(runner, ending.primary_button())
	var credits: CreditsScreen = runner.find_child("CreditsScreen", true, false)
	assert_object(credits).is_not_null()
	credits.close()
	await runner.simulate_frames(3)
	var stay: Button = runner.find_child("KeepGrowing", true, false)
	await _press(runner, stay)
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	web.close()
	await runner.simulate_frames(3)
	assert_object(runner.find_child("Overrun", true, false)).is_null()
	assert_int(game.mode()).is_equal(Game.Mode.READY)


func test_a_covered_dish_is_held_and_its_mark_counts_once() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	for cell: int in DishGrid.CELLS:
		game.sim().grid.set_mycelium(cell, 0, 0)
	await runner.simulate_frames(20)
	assert_int(game.mode()).is_equal(Game.Mode.RUNNING)
	assert_bool(game.sim().stand.is_active()).is_true()
	# The first mark and the last one, not one in every frame of the stand.
	assert_int(game.marks_passed()).is_equal(2)


func test_a_press_skips_the_celebration_to_its_stamp() -> void:
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"action_primary")
	await _action(runner, &"action_primary", false)
	for cell: int in DishGrid.CELLS:
		game.sim().grid.set_mycelium(cell, 0, 0)
	game.sim().ticks_left = 2
	await runner.simulate_frames(5)
	await await_millis(int(Game.TAKEOVER_SKIP_AFTER * 1000.0) + 200)
	await _action(runner, &"action_primary")
	await runner.simulate_frames(4)
	var stage: TakeoverStage = runner.find_child("TakeoverStage", true, false)
	assert_bool(stage.has_stamped()).is_true()


func test_shoulder_buttons_change_the_dish_and_the_page_of_the_web() -> void:
	_late_save(DishDefs.DISH_REACTOR)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _action(runner, &"page_prev")
	await _action(runner, &"page_prev", false)
	assert_int(game.sim().spec.dish).is_equal(DishDefs.DISH_COLD)
	await _action(runner, &"page_next")
	await _action(runner, &"page_next", false)
	await _action(runner, &"page_next")
	assert_int(game.sim().spec.dish).is_equal(DishDefs.DISH_REACTOR)
	game.open_mutations()
	await runner.simulate_frames(3)
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	assert_int(web.page()).is_equal(DishDefs.DISH_REACTOR)
	assert_bool(web.node_for("anchor").visible).is_true()
	assert_bool(web.node_for("vigor").visible).is_false()
	await _action(runner, &"page_next", false)
	# A sealed page can be looked at: it promises, but has nothing to buy.
	await _action(runner, &"page_next")
	assert_int(web.page()).is_equal(DishDefs.DISH_BLOOD)
	var buy: Button = web.find_child("Buy", true, false)
	assert_bool(buy.visible).is_false()
	assert_bool(web.node_for("septa").visible).is_false()
	web.show_page(DishDefs.DISH_LAB)
	assert_bool(buy.visible).is_false()
	await _action(runner, &"page_next", false)
	await _action(runner, &"page_next")
	assert_int(web.page()).is_equal(DishDefs.DISH_AGAR)
	assert_bool(buy.visible).is_true()


func test_the_web_turns_a_fork() -> void:
	_late_save(DishDefs.DISH_AGAR)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	game.open_mutations()
	await runner.simulate_frames(3)
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	assert_bool(web.buy(MutationDefs.by_id("runner"))).is_true()
	assert_int(web.node_for("cushion").state).is_equal(MutationNode.State.RESTING)
	assert_bool(web.buy(MutationDefs.by_id("cushion"))).is_true()
	assert_int(web.node_for("cushion").state).is_equal(MutationNode.State.MAXED)
	assert_int(web.node_for("runner").state).is_equal(MutationNode.State.RESTING)


func test_demo_ends_with_the_wishlist_screen_and_stays_on_dish_one() -> void:
	Platform.entitlements = _demo_entitlements()
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	await _consume(runner, game)
	var summary: RunSummary = runner.find_child("RunSummary", true, false)
	await _press(runner, summary.primary_button())
	var ending: EndScreen = runner.find_child("EndScreen", true, false)
	assert_str(String(ending.primary_button().name)).is_equal("Wishlist")
	await _press(runner, ending.primary_button())
	assert_object(runner.find_child("EndScreen", true, false)).is_not_null()
	var stay: Button = runner.find_child("KeepGrowing", true, false)
	await _press(runner, stay)
	var web: MutationWeb = runner.find_child("MutationWeb", true, false)
	web.close()
	await runner.simulate_frames(3)
	assert_int(game.sim().spec.dish).is_equal(DishDefs.DISH_AGAR)
	assert_int(game.mode()).is_equal(Game.Mode.READY)


func test_progress_is_restored_from_the_save_file() -> void:
	Save.data["biomass"] = 77
	Save.data["mutations"] = {"vigor": 2}
	Save.save_game()
	Save.data = SaveMigrations.defaults()
	Save.load_game()
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _start(runner)
	assert_float(game.sim().params.tip_life).is_greater(RunParams.new().tip_life)
	assert_int(SaveProfile.biomass(Save.data)).is_equal(77)
