extends GdUnitTestSuite


func after_test() -> void:
	Juice.reduced_motion = false
	Engine.time_scale = 1.0


func _control() -> Control:
	var control: Control = auto_free(Control.new())
	add_child(control)
	return control


func _swing(shake: ScreenShake, seconds: float) -> PackedVector2Array:
	var path: PackedVector2Array = PackedVector2Array()
	for frame: int in roundi(seconds * 60.0):
		path.append(shake.update(1.0 / 60.0))
	return path


func test_the_picture_swings_once_softly_and_comes_to_rest() -> void:
	var shake: ScreenShake = ScreenShake.new()
	assert_vector(shake.update(0.016)).is_equal(Vector2.ZERO)
	assert_bool(shake.swing()).is_true()
	assert_bool(shake.is_active()).is_true()
	var path: PackedVector2Array = _swing(shake, 1.0)
	var turns: int = 0
	var before: float = 0.0
	for index: int in path.size():
		assert_float(path[index].length()).is_less_equal(ScreenShake.MOST)
		# No jumps: half of the way in one frame at most.
		assert_float(absf(path[index].y - before)).is_less(ScreenShake.MOST * 0.5)
		turns += int(path[index].y * before < 0.0)
		before = path[index].y
		if index >= 30:
			assert_vector(path[index]).is_equal(Vector2.ZERO)
	assert_int(turns).is_equal(1)
	assert_bool(shake.is_active()).is_false()


func test_swings_never_add_up_and_rest_for_seconds() -> void:
	var shake: ScreenShake = ScreenShake.new()
	assert_bool(shake.swing()).is_true()
	assert_bool(shake.swing()).is_false()
	_swing(shake, 4.0)
	assert_bool(shake.swing()).is_false()
	assert_vector(shake.update(0.1)).is_equal(Vector2.ZERO)
	_swing(shake, 3.0)
	assert_bool(shake.swing()).is_true()


func test_the_shake_setting_and_reduced_motion_stop_all_movement() -> void:
	var off: ScreenShake = ScreenShake.new()
	off.strength = 0.0
	assert_bool(off.swing()).is_false()
	assert_vector(off.update(0.05)).is_equal(Vector2.ZERO)
	var full: ScreenShake = ScreenShake.new()
	var half: ScreenShake = ScreenShake.new()
	half.strength = 0.5
	full.swing()
	half.swing()
	assert_float(half.update(0.05).y).is_equal_approx(full.update(0.05).y * 0.5, 0.001)
	Juice.reduced_motion = true
	assert_vector(full.update(0.02)).is_equal(Vector2.ZERO)
	assert_bool(ScreenShake.new().swing()).is_false()


func test_pop_ends_at_full_scale() -> void:
	var control: Control = _control()
	var tween: Tween = Juice.pop(control, 0.05, 0.5)
	assert_vector(control.scale).is_equal(Vector2(0.5, 0.5))
	await tween.finished
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_punch_returns_to_full_scale() -> void:
	var control: Control = _control()
	var tween: Tween = Juice.punch(control, 0.2, 0.05)
	assert_float(control.scale.x).is_equal_approx(1.2, 0.001)
	await tween.finished
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_reduced_motion_skips_scale_animation() -> void:
	Juice.reduced_motion = true
	var control: Control = _control()
	Juice.pop(control, 0.05, 0.5)
	assert_vector(control.scale).is_equal(Vector2.ONE)
	Juice.punch(control, 0.5, 0.05)
	assert_vector(control.scale).is_equal(Vector2.ONE)


func test_fades() -> void:
	var control: Control = _control()
	var fade_in: Tween = Juice.fade_in(control, 0.05)
	assert_float(control.modulate.a).is_equal(0.0)
	await fade_in.finished
	assert_float(control.modulate.a).is_equal(1.0)
	await Juice.fade_out(control, 0.05).finished
	assert_float(control.modulate.a).is_equal(0.0)


func test_slide_in_ends_at_rest_position() -> void:
	var control: Control = _control()
	control.position = Vector2(100.0, 50.0)
	var tween: Tween = Juice.slide_in(control, Vector2(-40.0, 0.0), 0.05)
	assert_float(control.modulate.a).is_equal(0.0)
	assert_vector(control.position).is_equal(Vector2(60.0, 50.0))
	await tween.finished
	assert_vector(control.position).is_equal(Vector2(100.0, 50.0))
	assert_float(control.modulate.a).is_equal(1.0)


## A SceneTreeTimer divides the running frame by the slowed scale and may end far too early.
func _real_seconds(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func test_hit_stop_slows_then_restores_time() -> void:
	HitStop.trigger(get_tree(), 0.05, 0.1)
	assert_bool(HitStop.is_active()).is_true()
	assert_float(Engine.time_scale).is_equal_approx(0.1, 0.001)
	HitStop.trigger(get_tree(), 0.02, 0.5)
	assert_float(Engine.time_scale).is_equal_approx(0.1, 0.001)
	await _real_seconds(0.3)
	assert_bool(HitStop.is_active()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_hit_stop_is_skipped_with_reduced_motion() -> void:
	Juice.reduced_motion = true
	HitStop.trigger(get_tree(), 0.05, 0.1)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_hit_between_the_end_of_a_stop_and_the_next_frame_does_not_stay_slow() -> void:
	HitStop.trigger(get_tree(), 0.02, 0.1)
	while HitStop.is_active():
		OS.delay_msec(1)
	HitStop.trigger(get_tree(), 0.02, 0.1)
	await _real_seconds(0.2)
	assert_bool(HitStop.is_active()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)
