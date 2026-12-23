extends GdUnitTestSuite
## The dish stands still while it is played. Whole bot runs with everything that can happen
## in them, and in every frame the picture is at rest and the time runs at its normal speed.

const GAME: String = "res://src/game/game.tscn"
const FRAME: float = 1.0 / float(DishSim.TICKS_PER_SECOND)

var _dir: String


func before() -> void:
	_dir = create_temp_dir("still_picture")
	DevTools.force_automated = true
	Settings.use_path(_dir.path_join("settings.cfg"))
	Save.use_path(_dir.path_join("save.json"))


func before_test() -> void:
	Save.data = SaveMigrations.defaults()
	Settings.set_reduced_motion(false)
	Settings.set_screen_shake(1.0)


func after_test() -> void:
	Settings.set_reduced_motion(false)
	Settings.set_screen_shake(1.0)
	Engine.time_scale = 1.0


func after() -> void:
	DevTools.force_automated = false
	Save.data = SaveMigrations.defaults()


func _view_of(game: Game) -> DishView:
	return game.find_children("*", "DishView", true, false)[0] as DishView


## Plays with the bot, one frame of the game per tick, and returns the farthest the picture
## moved and how many frames it moved.
func _play(game: Game, bot: BotPlayer, until: Callable) -> Vector2:
	var view: DishView = _view_of(game)
	var most: float = 0.0
	var moved: int = 0
	for frame: int in 4000:
		if until.call():
			break
		if game.mode() == Game.Mode.RUNNING:
			bot.act(game.sim())
		game._process(FRAME)
		most = maxf(most, view.shake_offset.length())
		moved += int(view.shake_offset != Vector2.ZERO)
	return Vector2(most, moved)


func _open(runner: GdUnitSceneRunner) -> Game:
	await runner.simulate_frames(3)
	var game: Game = runner.scene()
	game.set_process(false)
	return game


func test_an_ordinary_run_never_moves_the_picture() -> void:
	var game: Game = await _open(scene_runner(GAME))
	var bot: BotPlayer = BotPlayer.new(SimRng.new(5))
	bot.act(game.sim())
	game.set("_mode", Game.Mode.RUNNING)
	var ended: Callable = func() -> bool: return game.mode() != Game.Mode.RUNNING
	var moved: Vector2 = _play(game, bot, ended)
	assert_int(game.sim().ticks).is_greater(900)
	assert_int(game.sim().nutrients_eaten).is_greater(3)
	assert_bool(game.sim().consumed).is_false()
	assert_vector(moved).is_equal(Vector2.ZERO)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_no_dish_moves_before_its_end_however_much_happens() -> void:
	var game: Game = await _open(scene_runner(GAME))
	var overlay: DishOverlay = _view_of(game).overlay
	for dish: int in DishDefs.DISH_COUNT:
		var shake: ScreenShake = ScreenShake.new()
		var fx: RunFx = RunFx.new(overlay, shake, get_tree())
		var sim: DishSim = DishSim.new(
			DishDefs.spec(dish, DishDefs.MAX_TIER),
			MutationRules.params(LateRun.levels(dish), LateRun.many_runs()),
			SimRng.new(11)
		)
		var bot: BotPlayer = BotPlayer.new(SimRng.new(3))
		var swings: int = 0
		var active: bool = false
		while sim.phase != DishSim.Phase.ENDED:
			bot.act(sim)
			sim.step()
			fx.consume(sim)
			var offset: Vector2 = shake.update(FRAME)
			swings += int(shake.is_active() and not active)
			active = shake.is_active()
			if dish != DishDefs.DISH_LAB or sim.hazards.lines.lines_left > 0:
				assert_vector(offset).is_equal(Vector2.ZERO)
				assert_float(Engine.time_scale).is_equal(1.0)
		# In the lab only the fall of the last machine counts.
		assert_int(swings).is_less_equal(1 if dish == DishDefs.DISH_LAB else 0)
		while HitStop.is_active() or Engine.time_scale != 1.0:
			await get_tree().process_frame


func test_an_eaten_dish_moves_the_picture_once_by_a_few_pixels() -> void:
	for allowed: bool in [true, false]:
		Settings.set_screen_shake(1.0 if allowed else 0.0)
		var game: Game = await _open(scene_runner(GAME))
		var bot: BotPlayer = BotPlayer.new(SimRng.new(5))
		bot.act(game.sim())
		game.set("_mode", Game.Mode.RUNNING)
		game._process(FRAME)
		for cell: int in DishGrid.CELLS:
			game.sim().grid.set_mycelium(cell, 0, 0)
		game.sim().ticks_left = 2
		var over: Callable = func() -> bool:
			return game.is_lingering() or game.mode() == Game.Mode.SUMMARY
		var moved: Vector2 = _play(game, bot, over)
		assert_bool(game.sim().consumed).is_true()
		# The first time the dish stays until the player goes on, after that the summary comes.
		assert_bool(game.is_lingering()).is_equal(allowed)
		if allowed:
			assert_float(moved.x).is_between(1.0, ScreenShake.MOST)
			assert_float(moved.y * FRAME).is_less(0.5)
		else:
			assert_vector(moved).is_equal(Vector2.ZERO)
			assert_float(Engine.time_scale).is_equal(1.0)
		while HitStop.is_active() or Engine.time_scale != 1.0:
			await get_tree().process_frame
