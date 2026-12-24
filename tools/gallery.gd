extends "res://tools/autoplay_hands.gd"
## Pictures of every screen and of all six dishes at fixed moments, for before and after
## pairs. The same save, the same seeds and the same ticks every time, so two versions of the
## game can be laid side by side.
##
## Run: tools\gallery.cmd NAME [WxH]     files go to out\gallery\NAME, or below the folder in
##   the environment variable GALLERY_DIR
##   a name that ends in _sk is Slovak, --phone shows the phone layout, --demo the demo menu
##   --only=dishes, screens, forks or strip takes just that part, --dish=N one dish
##   --young: the page of the dish is not grown yet, --other: the second side of every fork

const SETTINGS_PATH: String = "user://gallery_settings.cfg"
const SAVE_PATH: String = "user://gallery_save.json"
## Ticks of a late run that are looked at.
const MOMENTS: PackedInt32Array = [150, 420, 700]
## The same for the last stand, counted from its start.
const STAND_MOMENTS: Array[int] = [70, 150, 250]
const STRIP_SHOTS: int = 8

var argument: String = "now"

var _folder: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root: String = OS.get_environment("GALLERY_DIR")
	if root.is_empty():
		root = ProjectSettings.globalize_path("res://out/gallery")
	_folder = root.path_join(argument)
	DirAccess.make_dir_recursive_absolute(_folder)
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Settings.set_language("sk" if argument.ends_with("_sk") else "en")
	Save.use_path(SAVE_PATH)
	var words: PackedStringArray = DevTools.user_arguments()
	if words.has("--demo"):
		Platform.entitlements = Entitlements.new(
			Platform.backend, Platform.iap, Entitlements.Model.PREMIUM, true, {}, ""
		)
	var only: String = DevTools.argument(words, "--only")
	await _wait(1.0)
	SceneRouter.go_to_menu()
	await _wait(2.5)
	if only.is_empty() or only == "screens":
		await _screens()
	if words.has("--demo"):
		get_tree().quit(1 if _failed else 0)
		return
	var single: String = DevTools.argument(words, "--dish")
	for dish: int in DishDefs.DISH_COUNT:
		if not single.is_empty() and single.to_int() != dish + 1:
			continue
		if only.is_empty() or only == "dishes":
			await _dish(dish)
		if only == "strip":
			await _strip(dish)
	if only.is_empty() or only == "forks":
		await _forks()
	get_tree().quit(1 if _failed else 0)


## The panel of every side of a fork in the web.
func _forks() -> void:
	await _open_dish(1)
	await _press("MutationsButton")
	var web: MutationWeb = get_tree().root.find_child("MutationWeb", true, false) as MutationWeb
	if web == null:
		_fail("no mutation web")
		return
	web.show_page(0)
	await _wait(0.8)
	for def: MutationDef in MutationDefs.all():
		if def.is_fork():
			web.node_for(def.id).grab_focus()
			await _wait(0.5)
			await _picture("fork_" + def.id)


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var file: String = "%s/%s.jpg" % [_folder, label]
	if image.save_jpg(file, 0.92) != OK:
		_fail("cannot save %s" % file)


func _screens() -> void:
	await _picture("menu_first")
	for entry: Array in [["Settings", "settings"], ["Credits", "credits"], ["Quit", "quit"]]:
		var button: Node = get_tree().current_scene.find_child(str(entry[0]), true, false)
		if button is Button:
			(button as Button).pressed.emit()
			await _wait(0.7)
			await _picture(str(entry[1]))
			await _key(KEY_ESCAPE)
			await _wait(0.5)
	SceneRouter.go_to_game()
	await _wait(1.5)
	await _picture("first_ready")
	_fast_forward(700)
	await _wait(0.3)
	await _picture("first_run")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _picture("pause")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_fast_forward(5000)
	await _wait(2.4)
	await _picture("first_summary")
	await _press("Mutations")
	await _picture("first_web")
	for page: int in range(1, DishDefs.DISH_COUNT):
		await _key(KEY_E)
		await _wait(1.6)
		await _picture("sealed_%d" % (page + 1))


func _press(node_name: String) -> void:
	var button: Node = get_tree().current_scene.find_child(node_name, true, false)
	if button is Button:
		(button as Button).pressed.emit()
	await _wait(1.0)


## A save in which this dish has seen all its tiers and the web is grown.
func _late_save(dish: int) -> void:
	Save.data = SaveMigrations.defaults()
	var dishes: Dictionary = {str(dish): {"runs": 7 if dish > 0 else 9, "best": 0.7}}
	for before: int in dish:
		dishes[str(before)] = {"runs": 12, "best": 1.0, "consumed": true}
	Save.data["dishes"] = dishes
	Save.data["runs"] = 9 + 9 * dish
	Save.data["biomass"] = 320 * (dish + 1)
	var words: PackedStringArray = DevTools.user_arguments()
	var own_page: int = dish - 1 if words.has("--young") else dish
	var defs: Array[MutationDef] = MutationDefs.all()
	if words.has("--other"):
		defs.reverse()
	var owned: Dictionary = {}
	for def: MutationDef in defs:
		if def.dish_required <= own_page and not (def.is_fork() and owned.has(def.other_side)):
			owned[def.id] = def.max_level
	Save.data["mutations"] = owned
	for hint: String in [
		"did_steer", "did_burst", "did_prune", "did_kill", "did_swat", "did_cure", "did_shatter"
	]:
		SaveProfile.mark_hint(Save.data, hint)
	SaveProfile.set_current_dish(Save.data, dish)


func _open_dish(dish: int) -> void:
	_late_save(dish)
	SceneRouter.go_to_game()
	await _wait(1.6)


func _dish(dish: int) -> void:
	await _open_dish(dish)
	var label: String = "dish%d_" % (dish + 1)
	await _picture(label + "ready")
	var sim: DishSim = _sim()
	for moment: int in MOMENTS:
		if sim.phase == DishSim.Phase.ENDED or sim.stand.is_active():
			break
		_fast_forward(moment - sim.ticks)
		await _wait(0.12)
		await _picture(label + "%03d" % moment)
	await _stand(label)
	_fast_forward(9000)
	await _wait(0.9)
	await _picture(label + "takeover")
	for attempt: int in 60:
		if get_tree().current_scene.find_child("RunSummary", true, false) != null:
			break
		if (get_tree().current_scene as Game).is_lingering():
			await _wait(0.6)
			await _picture(label + "eaten")
			await _key(KEY_ENTER)
		await _wait(0.2)
	await _wait(1.5)
	await _picture(label + "summary")
	await _press("Mutations")
	await _picture(label + "ending" if sim.consumed else label + "web")
	if sim.consumed:
		await _press("NextDish" if dish + 1 < DishDefs.DISH_COUNT else "KeepGrowing")
		await _picture(label + "web")


## The last stand, so many ticks after the dish began to fight back.
func _stand(label: String) -> void:
	var sim: DishSim = _sim()
	for tick: int in 1500:
		if sim.stand.is_active() or sim.phase != DishSim.Phase.RUNNING:
			break
		_fast_forward(1)
	var since: int = sim.ticks
	for moment: int in STAND_MOMENTS:
		_fast_forward(since + moment - sim.ticks)
		if sim.phase != DishSim.Phase.RUNNING:
			return
		await _wait(0.12)
		await _picture(label + "stand_%03d" % moment)


## Eight frames, 100 ms apart, of a late run with the hand on the dish.
func _strip(dish: int) -> void:
	await _open_dish(dish)
	_fast_forward(400)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(5))
	bot.aim(_sim())
	var at: Vector2 = _window_point(get_tree().current_scene, bot.target)
	_mouse_move(at)
	_mouse_button(at, true)
	for index: int in STRIP_SHOTS:
		await _picture("strip%d_%d" % [dish + 1, index])
		await _wait(0.1)
	_mouse_button(at, false)


func _sim() -> DishSim:
	var game: Game = get_tree().current_scene as Game
	return game.sim()


## Plays with the bot as fast as the computer can. The last half second keeps its events, so
## the picture has its effects.
func _fast_forward(ticks: int) -> void:
	var game: Game = get_tree().current_scene as Game
	var sim: DishSim = game.sim()
	var bot: BotPlayer = BotPlayer.new(SimRng.new(2026 + sim.ticks))
	if sim.phase == DishSim.Phase.READY:
		var spot: Vector2 = bot.choose_drop(sim)
		_start(game, spot)
	for tick: int in ticks:
		if sim.phase != DishSim.Phase.RUNNING:
			return
		bot.act(sim)
		sim.step()
		if tick < ticks - 15:
			sim.events.clear()


## The game learns of the drop through the same door as from a mouse.
func _start(game: Game, spot: Vector2) -> void:
	game.set("_pointer", spot)
	game.call("_pointer_button", true, false)
	game.call("_pointer_button", false, false)
