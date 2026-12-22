extends GdUnitTestSuite


func test_every_radius_finds_a_disc_that_is_at_least_as_large() -> void:
	for radius: float in [0.5, 4.0, 5.0, 16.0, 40.0, 64.0]:
		var level: int = SoftBrush.level_for(radius)
		assert_int(level).is_greater_equal(0)
		assert_float(SoftBrush.RADII[level]).is_greater_equal(radius)
	assert_int(SoftBrush.level_for(65.0)).is_equal(-1)


func test_the_discs_are_full_in_the_middle_and_clear_at_the_edge() -> void:
	var image: Image = SoftBrush.texture().get_image()
	var left: float = 0.0
	for radius: float in SoftBrush.RADII:
		var middle: int = int(radius + SoftBrush.EDGE)
		assert_float(image.get_pixel(int(left) + middle, middle).a).is_equal(1.0)
		assert_float(image.get_pixel(int(left), middle).a).is_equal(0.0)
		assert_float(image.get_pixel(int(left) + middle, 0).a).is_equal(0.0)
		left += (radius + SoftBrush.EDGE) * 2.0
	assert_int(image.get_width()).is_equal(int(left))


func test_a_comb_is_clear_outside_and_dark_inside() -> void:
	var image: Image = SoftBrush.comb().get_image()
	@warning_ignore("integer_division")
	var middle: int = SoftBrush.COMB_PIXELS / 2
	assert_float(image.get_pixel(0, 0).a).is_equal(0.0)
	assert_float(image.get_pixel(middle, middle).a).is_equal(1.0)
	assert_float(image.get_pixel(middle, middle - 9).v).is_less(0.5)
