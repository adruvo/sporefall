extends Node
## Scripted visual playtest. It really plays: menu -> settings -> a first run that ends on
## the clock (loss) -> summary -> mutation web with purchases -> a second run with pause ->
## a late-game run that consumes the dish (win) -> ending -> dish 2 -> back to the menu,
## save reloaded from disk -> quit. Input is real mouse, key and gamepad events; a PNG of
## every distinct screen and of the busiest moments goes to out/autoplay/.
## Needs a real window (not --headless), screenshots come from the rendered viewport.
##
## Run: tools\autoplay.cmd            (or: godot --path . -- --autoplay=smoke)
## Exit code 0 means every step saw the screen it expected.

const OUT_DIR: String = "res://out/autoplay"
const SETTINGS_PATH: String = "user://autoplay_settings.cfg"
const SAVE_PATH: String = "user://autoplay_save.json"

## Scenario name from --autoplay=NAME. "smoke" is the full walk, "quick" skips settings.
var argument: String = "smoke"

var _shot_index: int = 0
var _failed: bool = false
var _rng: SimRng = SimRng.new(2026)
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _measuring: bool = false
var _last_usec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for old: String in DirAccess.get_files_at(OUT_DIR):
		if old.ends_with(".png"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT_DIR.path_join(old)))
	# Keeps Godot from importing the screenshots as project assets.
	FileAccess.open("res://out/.gdignore", FileAccess.WRITE).close()
	# Never touch the developer's real settings and save.
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Settings.set_language("en")
	Save.use_path(SAVE_PATH)
	await _smoke()
	if _failed:
		get_tree().quit(1)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _measuring:
		_frame_usec.append(now - _last_usec)
	_last_usec = now


func _smoke() -> void:
	await _wait(2.5)
	_expect_scene("MainMenu")
	await _shot("menu")
	if argument != "quick":
		await _walk_settings()
	await _key(KEY_ENTER)
	await _wait(1.2)
	_expect_scene("Game")
	await _shot("game_ready")
	# Run 1: a fresh colony, ends on the clock.
	await _play_run({120: "run1_early", 600: "run1_mid", 1000: "run1_late"}, false)
	await _wait(1.6)
	_expect_node("RunSummary")
	await _shot("summary_time_up")
	await _key(KEY_ENTER)
	await _wait(0.6)
	_expect_node("MutationWeb")
	await _shot("web_first_visit")
	await _key(KEY_ENTER)
	await _wait(0.3)
	await _shot("web_bought")
	if SaveProfile.mutation_count(Save.data) < 1:
		_fail("no mutation was bought in the web")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	await _wait(0.3)
	await _shot("web_browsing")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _shot("web_gamepad")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	# Run 2: pause in the middle.
	await _play_run({300: "run2_paused"}, true)
	await _wait(1.6)
	_expect_node("RunSummary")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _wait(0.6)
	_expect_scene("Game")
	# Late game: grant the whole dish 1 web, as after about 14 runs, and consume the dish.
	_grant_mutations()
	await _reload_game()
	_measuring = true
	await _play_run({200: "late_early", 450: "late_busy", 700: "late_busiest"}, false)
	_measuring = false
	_report_frames()
	await _wait(0.9)
	await _shot("takeover")
	await _wait(2.8)
	_expect_node("RunSummary")
	await _shot("summary_consumed")
	if not SaveProfile.dish_consumed(Save.data, 0):
		_fail("the late game run did not consume dish 1")
	await _key(KEY_ENTER)
	await _wait(0.7)
	_expect_node("EndScreen")
	await _shot("ending")
	await _key(KEY_ENTER)
	await _wait(0.7)
	_expect_node("MutationWeb")
	await _shot("web_late")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _shot("dish2_ready")
	await _play_seconds(9.0)
	await _shot("dish2_lamp")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_node("PauseMenu")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _wait(0.5)
	await _shot("pause_confirm")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _wait(1.4)
	_expect_scene("MainMenu")
	# Resume from the save file: drop what is in memory and read the disk again.
	var bank: int = SaveProfile.biomass(Save.data)
	Save.data = {}
	Save.load_game()
	if SaveProfile.biomass(Save.data) != bank or SaveProfile.top_dish(Save.data) != 1:
		_fail("progress was not restored from the save file")
	await _reload_menu()
	await _shot("menu_continue")
	Settings.set_language("sk")
	await _wait(0.4)
	await _shot("menu_slovak")
	Settings.set_language("en")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_node("ConfirmDialog")
	await _shot("quit_confirm")
	if _failed:
		return
	print("AUTOPLAY OK: %d screenshots in %s" % [_shot_index, OUT_DIR])
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)


func _walk_settings() -> void:
	await _key(KEY_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _shot("menu_gamepad_hints")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("SettingsScreen")
	await _shot("settings")
	for step: int in 9:
		await _key(KEY_DOWN)
	await _wait(0.3)
	await _shot("settings_lower")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _key(KEY_UP)


## Plays one run with real mouse input until it ends. shots maps a sim tick to a
## screenshot label. With pause_once the run is paused and resumed at the first shot.
func _play_run(shots: Dictionary[int, String], pause_once: bool) -> void:
	var game: Node = get_tree().current_scene
	var sim: DishSim = _sim_of(game)
	if sim == null:
		_fail("no sim in the game scene")
		return
	var bot: BotPlayer = BotPlayer.new(_rng)
	var spot: Vector2 = bot.choose_drop(sim)
	await _click(game, spot)
	if sim.phase != DishSim.Phase.RUNNING:
		_fail("the spore did not drop")
		return
	var pending: Array[int] = shots.keys()
	pending.sort()
	var round_index: int = 0
	while sim.phase == DishSim.Phase.RUNNING:
		round_index += 1
		bot.aim(sim)
		if bot.steering:
			await _hold_at(game, bot.target, 0.38)
		else:
			await _wait(0.2)
		if round_index % 4 == 0:
			var patch: Vector2 = _dense_patch(sim)
			if patch != Vector2.ZERO:
				await _click(game, patch)
		if round_index % 9 == 5 and sim.tip_count > 3:
			var tip: Vector2 = Vector2(sim.tip_x[0], sim.tip_y[0])
			await _swipe(game, tip + Vector2(-9.0, -7.0), tip + Vector2(9.0, 7.0))
		if not pending.is_empty() and sim.ticks >= pending[0]:
			var label: String = shots[pending[0]]
			pending.remove_at(0)
			if pause_once:
				pause_once = false
				await _key(KEY_ESCAPE)
				await _wait(0.5)
				_expect_node("PauseMenu")
				await _shot(label)
				await _key(KEY_ESCAPE)
				await _wait(0.4)
			else:
				await _shot(label)


## Plays for a while without waiting for the end of the run.
func _play_seconds(seconds: float) -> void:
	var game: Node = get_tree().current_scene
	var sim: DishSim = _sim_of(game)
	var bot: BotPlayer = BotPlayer.new(_rng)
	await _click(game, bot.choose_drop(sim))
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until and sim.phase == DishSim.Phase.RUNNING:
		bot.aim(sim)
		if bot.steering:
			await _hold_at(game, bot.target, 0.38)
		else:
			await _wait(0.2)


func _sim_of(game: Node) -> DishSim:
	if game == null or not game.has_method("sim"):
		return null
	var found: Variant = game.call("sim")
	if found is DishSim:
		var sim: DishSim = found
		return sim
	return null


func _dense_patch(sim: DishSim) -> Vector2:
	for attempt: int in 40:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 8.0)
		var at: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		at += Vector2.RIGHT.rotated(angle) * distance
		if sim.can_burst(at.x, at.y):
			return at
	return Vector2.ZERO


## Every node of the web that dish 1 offers, at its top level.
func _grant_mutations() -> void:
	var owned: Dictionary = {}
	for def: MutationDef in MutationDefs.all():
		if def.dish_required == 0:
			owned[def.id] = def.max_level
	Save.data["mutations"] = owned
	Save.save_game()


func _reload_game() -> void:
	SceneRouter.go_to_game()
	await _wait(1.2)
	_expect_scene("Game")


func _reload_menu() -> void:
	SceneRouter.go_to_menu()
	await _wait(2.6)
	_expect_scene("MainMenu")


func _report_frames() -> void:
	if _frame_usec.is_empty():
		return
	var sorted: Array = Array(_frame_usec)
	sorted.sort()
	var total: int = 0
	for value: int in _frame_usec:
		total += value
	var average: float = float(total) / float(_frame_usec.size()) / 1000.0
	var p95: int = sorted[int(float(sorted.size()) * 0.95)]
	var worst: int = sorted[sorted.size() - 1]
	print(
		(
			"AUTOPLAY late run frame ms: avg=%.2f p95=%.2f max=%.2f (%d frames, vsync on)"
			% [average, p95 / 1000.0, worst / 1000.0, _frame_usec.size()]
		)
	)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


## Window position of a dish grid point, for mouse events.
func _window_point(game: Node, grid_point: Vector2) -> Vector2:
	var canvas: Vector2 = game.call("grid_to_screen", grid_point)
	return get_tree().root.get_final_transform() * canvas


func _mouse_move(at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = Vector2.ONE
	Input.parse_input_event(event)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	Input.parse_input_event(event)


## Short tap on a grid point: drops the spore or bursts a patch.
func _click(game: Node, grid_point: Vector2) -> void:
	var at: Vector2 = _window_point(game, grid_point)
	_mouse_move(at)
	await _wait(0.03)
	_mouse_button(at, true)
	await _wait(0.05)
	_mouse_button(at, false)
	await _wait(0.05)


## Press and hold on a grid point: pulls the hyphae toward it.
func _hold_at(game: Node, grid_point: Vector2, seconds: float) -> void:
	var at: Vector2 = _window_point(game, grid_point)
	_mouse_move(at)
	await _wait(0.02)
	_mouse_button(at, true)
	await _wait(seconds)
	_mouse_button(at, false)
	await _wait(0.03)


## Fast stroke between two grid points: prunes what it crosses.
func _swipe(game: Node, from: Vector2, to: Vector2) -> void:
	var start: Vector2 = _window_point(game, from)
	var finish: Vector2 = _window_point(game, to)
	_mouse_move(start)
	await _wait(0.02)
	_mouse_button(start, true)
	for step: int in range(1, 5):
		await get_tree().process_frame
		_mouse_move(start.lerp(finish, float(step) / 4.0))
	await get_tree().process_frame
	_mouse_button(finish, false)
	await _wait(0.05)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_shot_index += 1
	var file: String = "%s/%02d_%s.png" % [OUT_DIR, _shot_index, label]
	var error: Error = image.save_png(ProjectSettings.globalize_path(file))
	if error != OK:
		_fail("cannot save %s" % file)


func _expect_scene(scene_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.name != scene_name:
		_fail("expected scene %s, got %s" % [scene_name, scene.name if scene != null else "null"])


func _expect_node(node_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.find_child(node_name, true, false) == null:
		_fail("expected node %s on screen" % node_name)


func _fail(message: String) -> void:
	_failed = true
	printerr("AUTOPLAY FAIL: %s" % message)
