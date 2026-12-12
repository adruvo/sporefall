extends GdUnitTestSuite


func test_short_still_press_is_a_tap() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.press(Vector2(50, 50), 1.0)
	assert_bool(reader.is_steering()).is_true()
	reader.release(Vector2(51, 50), 1.1)
	assert_bool(reader.is_steering()).is_false()
	assert_bool(reader.take_tap()).is_true()
	assert_vector(reader.tap_position).is_equal(Vector2(50, 50))
	assert_bool(reader.take_tap()).is_false()


func test_long_hold_steers_and_is_no_tap() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.press(Vector2(50, 50), 1.0)
	for frame: int in 30:
		reader.move(Vector2(50.0 + float(frame) * 0.5, 50.0), 1.0 + float(frame) / 60.0)
		reader.idle(1.0 + float(frame) / 60.0)
		assert_bool(reader.is_steering()).is_true()
	reader.release(Vector2(65, 50), 1.6)
	assert_bool(reader.take_tap()).is_false()
	assert_int(reader.take_cuts().size()).is_equal(0)


func test_fast_swipe_cuts_and_stops_when_the_pointer_rests() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.press(Vector2(20, 50), 2.0)
	for frame: int in range(1, 7):
		reader.move(Vector2(20.0 + float(frame) * 8.0, 50.0), 2.0 + float(frame) / 60.0)
	assert_bool(reader.cutting).is_true()
	assert_bool(reader.is_steering()).is_false()
	var cuts: PackedVector2Array = reader.take_cuts()
	assert_int(cuts.size()).is_greater_equal(8)
	assert_int(cuts.size() % 2).is_equal(0)
	assert_vector(cuts[cuts.size() - 1]).is_equal(Vector2(68, 50))
	assert_int(reader.take_cuts().size()).is_equal(0)
	reader.idle(2.5)
	assert_bool(reader.cutting).is_false()
	assert_bool(reader.is_steering()).is_true()
	reader.release(Vector2(68, 50), 2.6)
	assert_bool(reader.take_tap()).is_false()


func test_quick_swipe_is_a_cut_not_a_tap() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.press(Vector2(20, 50), 0.0)
	reader.move(Vector2(40, 50), 0.016)
	reader.release(Vector2(60, 50), 0.033)
	assert_bool(reader.take_tap()).is_false()
	assert_int(reader.take_cuts().size()).is_greater_equal(2)


func test_forced_cut_cuts_at_any_speed() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.press(Vector2(20, 50), 0.0, true)
	reader.move(Vector2(20.5, 50), 0.5)
	reader.idle(2.0)
	assert_bool(reader.cutting).is_true()
	assert_int(reader.take_cuts().size()).is_equal(2)


func test_moves_without_press_and_cancel() -> void:
	var reader: GestureReader = GestureReader.new()
	reader.move(Vector2(5, 5), 0.0)
	reader.release(Vector2(5, 5), 0.1)
	assert_vector(reader.position).is_equal(Vector2(5, 5))
	assert_bool(reader.take_tap()).is_false()
	reader.press(Vector2(5, 5), 1.0)
	reader.cancel()
	assert_bool(reader.pressed).is_false()
	reader.release(Vector2(5, 5), 1.05)
	assert_bool(reader.take_tap()).is_false()
