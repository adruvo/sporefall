extends GdUnitTestSuite
## Phone behaviour that can be checked without a phone: back button, safe area, vibration
## setting, frame report, arguments for debug builds.


func after_test() -> void:
	SafeArea.forced = Vector4(-1.0, 0.0, 0.0, 0.0)
	Mobile.pretend_phone(false)
	Haptics.enabled = true
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func test_back_button_is_a_cancel_press_that_keeps_the_touch_hints() -> void:
	var probe: KeyProbe = auto_free(KeyProbe.new())
	add_child(probe)
	InputHints.set_device(InputGlyphs.Device.TOUCH)
	Mobile.press_back()
	assert_int(probe.cancels).is_equal(1)
	assert_int(probe.pauses).is_equal(1)
	assert_int(InputHints.device).is_equal(InputGlyphs.Device.TOUCH)
	assert_bool(InputHints.locked).is_false()
	assert_bool(get_tree().quit_on_go_back).is_false()


func test_phone_mode_can_be_previewed() -> void:
	assert_bool(Mobile.is_phone()).is_false()
	Mobile.pretend_phone(true)
	assert_bool(Mobile.is_phone()).is_true()


func test_safe_area_math() -> void:
	var window: Vector2 = Vector2(1080.0, 2400.0)
	var insets: Vector4 = SafeArea.from_rect(Rect2(0.0, 130.0, 1080.0, 2210.0), window)
	assert_vector(insets).is_equal(Vector4(0.0, 130.0, 0.0, 60.0))
	assert_vector(SafeArea.from_rect(Rect2(), window)).is_equal(Vector4.ZERO)
	var canvas: Vector4 = SafeArea.to_canvas(insets, window, Vector2(540.0, 1200.0))
	assert_vector(canvas).is_equal(Vector4(0.0, 65.0, 0.0, 30.0))
	assert_vector(SafeArea.to_canvas(insets, Vector2.ZERO, window)).is_equal(Vector4.ZERO)
	assert_vector(SafeArea.window_insets()).is_equal(Vector4.ZERO)


func test_safe_area_keeps_a_control_inside_and_follows_changes() -> void:
	var control: Control = Control.new()
	SafeArea.keep(control)
	SafeArea.forced = Vector4(0.0, 100.0, 0.0, 50.0)
	add_child(control)
	var expected: Vector4 = SafeArea.insets(control)
	assert_float(expected.y).is_greater(0.0)
	assert_float(control.offset_top).is_equal_approx(expected.y, 0.01)
	assert_float(control.offset_bottom).is_equal_approx(-expected.w, 0.01)
	SafeArea.forced = Vector4.ZERO
	SafeArea.refresh(get_tree())
	assert_float(control.offset_top).is_equal_approx(0.0, 0.01)
	control.free()
	SafeArea.refresh(get_tree())


func test_haptics_follow_the_setting_and_are_rate_limited() -> void:
	var before: int = Haptics.played
	OS.delay_msec(Haptics.GAP_MSEC + 5)
	Haptics.play(Haptics.Kind.LIGHT)
	Haptics.play(Haptics.Kind.HEAVY)
	assert_int(Haptics.played).is_equal(before + 1)
	Haptics.enabled = false
	OS.delay_msec(Haptics.GAP_MSEC + 5)
	Haptics.play(Haptics.Kind.HEAVY)
	assert_int(Haptics.played).is_equal(before + 1)


func test_haptics_setting_is_applied_and_saved() -> void:
	Settings.use_path(create_temp_dir("mobile").path_join("settings.cfg"))
	Settings.set_haptics(false)
	assert_bool(Haptics.enabled).is_false()
	var copy: SettingsData = SettingsData.new()
	copy.read_config(Settings.data.to_config())
	assert_bool(copy.haptics).is_false()
	copy.reset()
	assert_bool(copy.haptics).is_true()
	Settings.set_haptics(true)
	assert_bool(Haptics.enabled).is_true()


func test_frame_report() -> void:
	assert_str(FrameStats.report(PackedFloat32Array())).contains("no frames")
	var samples: PackedFloat32Array = PackedFloat32Array()
	for index: int in 99:
		samples.append(16.0)
	samples.append(50.0)
	var line: String = FrameStats.report(samples)
	assert_str(line).contains("100 frames, avg 16.3 ms (61 fps), p95 16.0 ms, max 50.0 ms")


func test_phone_arguments_are_split_like_a_command_line() -> void:
	var parsed: PackedStringArray = DevTools.parse_arguments("--frame-stats --bench=300\r\n")
	assert_array(parsed).is_equal(["--frame-stats", "--bench=300"])
	assert_array(DevTools.user_arguments()).is_equal(OS.get_cmdline_user_args())


func test_touch_made_mouse_clicks_do_not_bring_keyboard_hints_back() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.device = InputEvent.DEVICE_ID_EMULATION
	assert_int(InputGlyphs.device_for_event(click)).is_equal(-1)
	click.device = 0
	assert_int(InputGlyphs.device_for_event(click)).is_equal(InputGlyphs.Device.KEYBOARD)
	var back: InputEventKey = InputEventKey.new()
	back.keycode = KEY_BACK
	assert_int(InputGlyphs.device_for_event(back)).is_equal(-1)


class KeyProbe:
	extends Node
	var cancels: int = 0
	var pauses: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_cancel"):
			cancels += 1
		if event.is_action_pressed(&"pause"):
			pauses += 1
