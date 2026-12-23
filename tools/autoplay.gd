extends "res://tools/autoplay_hands.gd"
## Scripted visual playtest. It really plays: menu -> settings -> a first run that ends on
## the clock (loss) -> summary -> mutation web with purchases -> a second run with pause ->
## a late-game run that consumes the dish (win) -> ending -> dish 2 -> back to the menu,
## save reloaded from disk -> quit. Input is real mouse, key and gamepad events; a PNG of
## every distinct screen and of the busiest moments goes to out/autoplay/.
## Needs a real window (not --headless), screenshots come from the rendered viewport.
##
## Run: tools\autoplay.cmd            (or: godot --path . -- --autoplay=smoke)
## Exit code 0 means every step saw the screen it expected.

const SETTINGS_PATH: String = "user://autoplay_settings.cfg"
const SAVE_PATH: String = "user://autoplay_save.json"
const HITCH_USEC: int = 50_000

## Scenario name from --autoplay=NAME. "smoke" is the full walk, "quick" skips settings,
## "late" plays only the dish 1 finale and "uv" only a late run of dish 2. "first" is the
## first quarter of an hour of a new player, "first_sk" the same in Slovak. "dish3" to
## "dish6" play one late run of that dish, "motion" takes frame sequences, "final" plays the
## last dish with its ending and "campaign" the whole game from the first spore to the
## epilogue, six times as fast.
var argument: String = "smoke"

var _hints_read: PackedStringArray = PackedStringArray()
var _rng: SimRng = SimRng.new(2026)
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _measuring: bool = false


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
	if argument in ["late", "uv", "motion", "final", "campaign"] or argument.begins_with("dish"):
		await _wait(2.0)
	if argument.begins_with("dish"):
		await _late_dish(argument.trim_prefix("dish").to_int() - 1)
		get_tree().quit(1 if _failed else 0)
		return
	match argument:
		"motion":
			await _motion()
			get_tree().quit(1 if _failed else 0)
		"final":
			await _final_dish()
			get_tree().quit(1 if _failed else 0)
		"campaign":
			await _campaign()
			get_tree().quit(1 if _failed else 0)
		"late":
			await _finale()
			get_tree().quit(1 if _failed else 0)
		"uv":
			await _uv_run()
			get_tree().quit(1 if _failed else 0)
		"first", "first_sk":
			await _first_visit()
			get_tree().quit(1 if _failed else 0)
		_:
			await _smoke()
	if _failed:
		get_tree().quit(1)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _measuring or OS.has_environment("SHOW_HITCHES"):
		_frame_usec.append(now - _last_usec)
		if now - _last_usec > HITCH_USEC:
			var sim: DishSim = _sim_of(get_tree().current_scene)
			var tick: int = sim.ticks if sim != null else -1
			print("AUTOPLAY hitch %.0f ms at tick %d" % [(now - _last_usec) / 1000.0, tick])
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
	await _finale()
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
	await _shot("dish2_first_run")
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
	await _uv_run()
	await _reload_menu()
	# Resume from the save file: drop what is in memory and read the disk again.
	var bank: int = SaveProfile.biomass(Save.data)
	var top: int = SaveProfile.top_dish(Save.data)
	Save.data = {}
	Save.load_game()
	if SaveProfile.biomass(Save.data) != bank or SaveProfile.top_dish(Save.data) != top:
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


## The first runs of somebody who has never seen the game: a fresh save, no settings, the
## node the web puts in front of them, and the next run right after.
func _first_visit() -> void:
	if argument == "first_sk":
		Settings.set_language("sk")
	await _wait(2.5)
	await _shot("menu")
	await _key(KEY_ENTER)
	await _wait(1.2)
	for run: int in range(1, 6):
		_expect_scene("Game")
		await _shot("run%d_ready" % run)
		var shots: Dictionary[int, String] = {}
		for tick: int in [60, 240, 480, 760, 1000]:
			if run == 1 or tick == 480 or tick == 1000:
				shots[tick] = "run%d_%04d" % [run, tick]
		await _play_run(shots, false)
		await _wait(0.25)
		await _shot("run%d_end" % run)
		await _wait(1.4)
		_expect_node("RunSummary")
		await _shot("run%d_summary" % run)
		await _key(KEY_ENTER)
		await _wait(0.8)
		_expect_node("MutationWeb")
		await _shot("run%d_web" % run)
		await _spend_all()
		await _shot("run%d_web_bought" % run)
		await _key(KEY_ESCAPE)
		await _wait(0.8)


## Buys the cheapest mutation again and again until the biomass is gone.
func _spend_all() -> void:
	var web: Node = get_tree().current_scene.find_child("MutationWeb", true, false)
	for attempt: int in 12:
		web.call("focus_best")
		var node: Control = get_viewport().gui_get_focus_owner()
		if node == null or not node is MutationNode:
			return
		await _key(KEY_ENTER)
		await _wait(0.2)


## The dish 1 run that wins, with the whole dish 1 web, and the takeover after it.
func _finale() -> void:
	_grant_mutations(0)
	await _reload_game()
	_measuring = true
	await _play_run(
		{150: "late_early", 330: "late_busy", 480: "late_busier", 600: "late_busiest"}, false
	)
	_measuring = false
	_report_frames()
	await _watch_takeover("takeover")


## The celebration takes 5.6 seconds; five looks at it and then the summary.
func _watch_takeover(label: String) -> void:
	await _wait(0.3)
	await _shot(label + "_start")
	await _wait(1.3)
	await _shot(label + "_middle")
	await _wait(1.6)
	await _shot(label + "_fruits")
	var stage: Node = get_tree().current_scene.find_child("TakeoverStage", true, false)
	for attempt: int in 80:
		if not stage is TakeoverStage or (stage as TakeoverStage).has_stamped():
			break
		await _wait(0.05)
	await _wait(0.3)
	await _shot(label + "_stamp")
	await _go_on()


## Opens a dish with the web a player has by then, after its first runs.
func _open_late(dish: int) -> bool:
	var dishes: Dictionary = {str(dish): {"runs": 7, "best": 0.7}}
	for before: int in dish:
		dishes[str(before)] = {"runs": 12, "best": 1.0, "consumed": true}
	Save.data["dishes"] = dishes
	_grant_mutations(dish)
	SaveProfile.set_current_dish(Save.data, dish)
	await _reload_game()
	var sim: DishSim = _sim_of(get_tree().current_scene)
	if sim == null or sim.spec.dish != dish:
		_fail("dish %d did not open" % (dish + 1))
		return false
	return true


func _late_dish(dish: int) -> void:
	if not await _open_late(dish):
		return
	var label: String = "dish%d_" % (dish + 1)
	await _shot(label + "ready")
	await _play_run(
		{130: label + "early", 300: label + "mid", 520: label + "busy", 800: label + "late"}, false
	)
	await _watch_takeover(label + "end")


func _final_dish() -> void:
	await _late_dish(DishDefs.DISH_LAB)
	_expect_node("RunSummary")
	await _shot("final_summary")
	await _key(KEY_ENTER)
	await _wait(1.4)
	_expect_node("EndScreen")
	await _shot("epilogue_start")
	await _wait(2.6)
	await _shot("epilogue_middle")
	await _wait(3.0)
	await _shot("epilogue")
	await _key(KEY_ENTER)
	await _wait(0.8)
	_expect_node("CreditsScreen")
	await _shot("epilogue_credits")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _wait(0.8)
	_expect_node("MutationWeb")
	await _shot("web_lab_page")


## Short sequences, a frame every 60 ms, for everything that is about movement.
func _motion() -> void:
	if not await _open_late(DishDefs.DISH_COLD):
		return
	var game: Node = get_tree().current_scene
	var sim: DishSim = _sim_of(game)
	var bot: BotPlayer = BotPlayer.new(_rng)
	await _click(game, bot.choose_drop(sim))
	await _burst_of_shots("drop", 8)
	while sim.ticks < 240:
		bot.aim(sim)
		await _hold_at(game, bot.target, 0.38)
	var at: Vector2 = _window_point(game, bot.target)
	_mouse_move(at)
	_mouse_button(at, true)
	await _burst_of_shots("pull", 10)
	_mouse_button(at, false)
	for attempt: int in 40:
		var cut: PackedVector2Array = bot.find_cut(sim)
		if cut.size() == 2:
			await _swipe(game, cut[0], cut[1])
			await _burst_of_shots("cut", 10)
			break
		await _wait(0.2)
	for attempt: int in 40:
		var patch: Vector2 = bot.find_burst(sim)
		if patch != Vector2.ZERO:
			await _click(game, patch)
			await _burst_of_shots("burst", 12)
			break
		await _wait(0.2)


func _burst_of_shots(label: String, count: int) -> void:
	for index: int in count:
		await _shot("%s_%02d" % [label, index])
		await _wait(0.06)


## The whole game with real input: every run, every purchase, every ending.
func _campaign() -> void:
	Engine.time_scale = 6.0
	await _reload_game()
	var clock: int = 0
	var seen: Dictionary[int, bool] = {}
	for run: int in range(1, 121):
		var sim: DishSim = _sim_of(get_tree().current_scene)
		var dish: int = sim.spec.dish
		await _play_run({}, false)
		clock += sim.ticks
		print(
			(
				"CAMPAIGN run %d dish %d tier %d covered %.0f%%"
				% [run, dish + 1, sim.spec.tier, sim.grid.coverage() * 100.0]
			)
		)
		await _go_on()
		await _press_until("Mutations", "RunSummary")
		await _until("EndScreen" if sim.consumed and not seen.has(dish) else "MutationWeb")
		if get_tree().current_scene.find_child("EndScreen", true, false) != null:
			seen[dish] = true
			await _wait(1.0)
			await _shot("campaign_end_%d" % (dish + 1))
			if dish == DishDefs.DISH_COUNT - 1:
				var minutes: float = float(clock) / float(DishSim.TICKS_PER_SECOND) / 60.0
				print("CAMPAIGN OK: %d runs, %.1f minutes inside runs" % [run, minutes])
				return
			await _key(KEY_ENTER)
			await _until("MutationWeb")
		if _failed:
			return
		await _wait(0.8)
		await _spend_all()
		await _press_until("Grow", "MutationWeb")
		await _wait(1.0)
	_fail("the campaign did not reach its ending in 120 runs")


func _open(node_name: String) -> bool:
	return get_tree().current_scene.find_child(node_name, true, false) != null


## An eaten dish waits for a press before it shows its numbers.
func _go_on() -> void:
	var game: Game = get_tree().current_scene as Game
	for attempt: int in 200:
		if game == null or game.is_lingering() or game.mode() == Game.Mode.SUMMARY:
			break
		await _wait(0.05)
	if game != null and game.is_lingering():
		await _shot("eaten")
		await _key(KEY_ENTER)
	await _until("RunSummary")


func _until(node_name: String) -> void:
	for attempt: int in 120:
		if _open(node_name):
			await _wait(0.6)
			return
		await _wait(0.25)
	_expect_node(node_name)


## Presses a button until the page it stands on is gone.
func _press_until(node_name: String, page: String) -> void:
	for attempt: int in 20:
		if not _open(page):
			return
		await _press_node(node_name)
		await _wait(0.6)
	_fail("%s does not close" % page)


func _press_node(node_name: String) -> void:
	var button: Node = get_tree().current_scene.find_child(node_name, true, false)
	if button is Button:
		var found: Button = button
		found.grab_focus()
		await _key(KEY_ENTER)


## A late run of dish 2: two lamps, blooms, flash marks and light fed rivals.
func _uv_run() -> void:
	if not await _open_late(DishDefs.DISH_UV):
		return
	await _play_run({130: "uv_early", 300: "uv_mid", 520: "uv_busy", 800: "uv_late"}, false)
	await _watch_takeover("uv_end")


func _walk_settings() -> void:
	await _key(KEY_RIGHT if Mobile.is_phone() else KEY_DOWN)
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
	await _key(KEY_LEFT if Mobile.is_phone() else KEY_UP)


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
		if argument.begins_with("first"):
			await _read_hint(game)
		if sim.stand.is_active():
			await _answer(game, sim)
		bot.aim(sim)
		if bot.steering:
			await _hold_at(game, bot.target, 0.38)
		else:
			await _wait(0.2)
		if round_index % 4 == 0:
			var patch: Vector2 = bot.find_burst(sim)
			if patch != Vector2.ZERO:
				await _click(game, patch)
		if round_index % 4 == 2:
			var cut: PackedVector2Array = bot.find_cut(sim)
			if cut.size() == 2:
				await _swipe(game, cut[0], cut[1])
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


## Does what the hint of the last stand asks for: a tap, a stroke or a pull.
func _answer(game: Node, sim: DishSim) -> void:
	var spot: Vector2 = BotReflexes.stand_burst(sim)
	if spot != Vector2.ZERO:
		await _click(game, spot)
	var stroke: PackedVector2Array = sim.stand.assault.stroke()
	if not stroke.is_empty():
		await _swipe(game, stroke[0], stroke[1])
	var pull: Vector2 = sim.stand.assault.pull_spot()
	if pull != Vector2.ZERO:
		await _hold_at(game, pull, 0.38)


## Somebody new reads a hint before doing what it says. One picture of each.
func _read_hint(game: Node) -> void:
	var hud: Node = game.find_child("Hud", true, false)
	if hud == null or not hud.has_method("hint_key"):
		return
	var key: String = hud.call("hint_key")
	if key.is_empty() or _hints_read.has(key):
		return
	_hints_read.append(key)
	await _wait(1.2)
	await _shot("hint_" + key.to_lower())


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
	return (game as Game).sim() if game is Game else null


## Every node of the web that is awake at a dish, at its top level, and one side per fork.
func _grant_mutations(dish: int) -> void:
	var owned: Dictionary = {}
	for def: MutationDef in MutationDefs.all():
		if def.dish_required <= dish and not (def.is_fork() and owned.has(def.other_side)):
			owned[def.id] = def.max_level
	Save.data["mutations"] = owned
	Save.save_game()


func _reload_game() -> void:
	SceneRouter.go_to_game()
	await _wait(1.2)
	while SceneRouter.is_transitioning:
		await get_tree().process_frame
	_expect_scene("Game")


func _reload_menu() -> void:
	SceneRouter.go_to_menu()
	await _wait(2.6)
	while SceneRouter.is_transitioning:
		await get_tree().process_frame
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
