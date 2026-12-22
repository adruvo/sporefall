extends GdUnitTestSuite
## Walks the real main menu scene with simulated keyboard and gamepad input.

const MENU: String = "res://src/ui/main_menu/main_menu.tscn"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("menu_navigation")


func before_test() -> void:
	var settings_path: String = _dir.path_join("settings.cfg")
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)
	Settings.use_path(settings_path)
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	Save.use_path(_dir.path_join("save.json"))
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func after() -> void:
	Settings.set_reduced_motion(false)
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func _focused() -> String:
	var owner_control: Control = get_viewport().gui_get_focus_owner()
	return String(owner_control.name) if owner_control != null else ""


func _key(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_pressed(key)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _pad(runner: GdUnitSceneRunner, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await runner.await_input_processed()
	await runner.simulate_frames(2)


func test_play_is_focused_first() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Play")


func test_keyboard_moves_focus_down_and_up() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Settings")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Credits")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Quit")
	await _key(runner, KEY_UP)
	await _key(runner, KEY_UP)
	assert_str(_focused()).is_equal("Settings")


func test_gamepad_moves_focus_and_switches_hints() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var hints: HintBar = runner.find_child("Hints")
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	assert_str(_focused()).is_equal("Settings")
	assert_array(Array(hints.shown_glyphs())).is_equal(["A", "B"])
	await _key(runner, KEY_UP)
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])


func test_enter_opens_settings_and_escape_returns_focus() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	assert_object(screen).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(HSlider)
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Settings")


func test_credits_open_roll_and_close_with_a_gamepad() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	await _pad(runner, JOY_BUTTON_A)
	var credits: CreditsScreen = runner.find_child("CreditsScreen", true, false)
	assert_object(credits).is_not_null()
	assert_str(_focused()).is_equal("Back")
	assert_str(tr("CREDITS_ENGINE_TEXT")).contains("Godot")
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("CreditsScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Credits")


func test_only_the_demo_shows_the_way_to_the_store() -> void:
	var before: Entitlements = Platform.entitlements
	var full: GdUnitSceneRunner = scene_runner(MENU)
	await full.simulate_frames(3)
	var hidden: Button = full.find_child("Store", true, false)
	assert_bool(hidden.visible).is_false()
	Platform.entitlements = Entitlements.new(
		Platform.backend, Platform.iap, Entitlements.Model.PREMIUM, true, {}, "unlock"
	)
	var demo: GdUnitSceneRunner = scene_runner(MENU)
	await demo.simulate_frames(3)
	var store: Button = demo.find_child("Store", true, false)
	assert_bool(store.visible).is_true()
	store.pressed.emit()
	Platform.entitlements = before


func test_gamepad_a_opens_settings_and_b_closes_it() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	await _pad(runner, JOY_BUTTON_A)
	assert_object(runner.find_child("SettingsScreen")).is_not_null()
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()


func test_settings_slider_changes_volume_with_keyboard() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_LEFT)
	assert_float(Settings.data.master_volume).is_equal_approx(0.9, 0.001)
	await _key(runner, KEY_ESCAPE)
	var saved: SettingsData = SettingsData.new()
	saved.load_from(_dir.path_join("settings.cfg"))
	assert_float(saved.master_volume).is_equal_approx(0.9, 0.001)


func test_settings_focus_cannot_escape_to_the_menu_below() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	for step: int in 30:
		await _key(runner, KEY_DOWN)
		var focused: Control = get_viewport().gui_get_focus_owner()
		assert_bool(focused != null and screen.is_ancestor_of(focused)).is_true()


func test_language_cycle_switches_texts_live() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	for step: int in 6:
		await _key(runner, KEY_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(OptionCycle)
	var cycle: OptionCycle = get_viewport().gui_get_focus_owner()
	assert_str(cycle.current_text()).is_equal("English")
	await _key(runner, KEY_RIGHT)
	assert_str(cycle.current_text()).is_equal("Slovenčina")
	assert_str(TranslationServer.get_locale()).is_equal("sk")
	assert_str(tr("MENU_PLAY")).is_equal("Hrať")
	await _key(runner, KEY_LEFT)
	assert_str(TranslationServer.get_locale()).is_equal("en")


func test_rebinding_a_key_from_the_settings_screen() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	for step: int in 11:
		await _key(runner, KEY_DOWN)
	var button: Button = get_viewport().gui_get_focus_owner()
	assert_str(button.text).is_equal("W")
	await _key(runner, KEY_ENTER)
	assert_bool(screen.is_listening()).is_true()
	await _key(runner, KEY_I)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	assert_str(InputGlyphs.action_text(&"move_up", InputGlyphs.Device.KEYBOARD)).is_equal("I")
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_ESCAPE)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	Settings.reset_bindings()


func test_escape_asks_before_quitting_and_cancel_is_default() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_ESCAPE)
	var dialog: ConfirmDialog = runner.find_child("ConfirmDialog")
	assert_object(dialog).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.cancel_button())
	await _key(runner, KEY_RIGHT)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.confirm_button())
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("ConfirmDialog", true, false)).is_null()
	assert_str(_focused()).is_equal("Play")


func test_progress_is_shown_from_save() -> void:
	var result: RunResult = RunResult.new()
	result.earned = 120
	result.coverage = 0.42
	SaveProfile.record_run(Save.data, result)
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var progress: Label = runner.find_child("Progress")
	assert_str(progress.text).is_equal("Dish 1 - Agar plate: best 42%")
	var bank: Label = runner.find_child("Bank")
	assert_str(bank.text).is_equal("Biomass %d - 0 mutations" % (120 + result.goal_reward))
	var play: Button = runner.find_child("Play")
	assert_str(play.text).is_equal("MENU_CONTINUE")
	Save.data = SaveMigrations.defaults()


func test_first_start_offers_play_and_shows_the_living_dish() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(5)
	var play: Button = runner.find_child("Play")
	assert_str(play.text).is_equal("MENU_PLAY")
	var progress: Label = runner.find_child("Progress")
	assert_bool(progress.visible).is_false()
	var dish: MenuDish = runner.find_child("MenuDish")
	assert_object(dish).is_not_null()
