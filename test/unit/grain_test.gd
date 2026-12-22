extends GdUnitTestSuite


func test_a_pattern_is_painted_once_and_shared() -> void:
	var first: NoiseTexture2D = Grain.pattern(0.02, 3)
	assert_object(Grain.pattern(0.02, 3)).is_same(first)
	assert_object(Grain.pattern(0.02, 4)).is_not_same(first)
	assert_int(first.width).is_equal(Grain.SIDE)


func test_the_boot_screen_knows_every_pattern() -> void:
	var known: PackedStringArray = PackedStringArray()
	for key: Vector2 in Grain.ALL:
		known.append("Grain.pattern(%.2f, %d)" % [key.x, int(key.y)])
	for path: String in [
		"res://src/game/dish_view.gd",
		"res://src/game/overrun.gd",
		"res://src/ui/widgets/backdrop.gd"
	]:
		var text: String = FileAccess.get_file_as_string(path)
		assert_int(text.count("Grain.pattern(")).is_greater(0)
		for call: String in known:
			text = text.replace(call, "")
		assert_int(text.count("Grain.pattern(")).is_equal(0)
