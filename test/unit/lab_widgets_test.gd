extends GdUnitTestSuite
## The instruments of the laboratory: readouts, the bench and the drawings of the web.


func test_dial_keeps_its_value_text_and_marks() -> void:
	var dial: Dial = auto_free(Dial.new())
	dial.value = 0.42
	dial.text = "42%"
	dial.marks = DishGoals.STEPS
	dial.next_mark = DishGoals.STEPS[2]
	assert_float(dial.value).is_equal_approx(0.42, 0.001)
	assert_str(dial.text).is_equal("42%")
	assert_int(dial.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_vial_and_housing_never_catch_a_press_meant_for_the_dish() -> void:
	var vial: Vial = auto_free(Vial.new())
	assert_int(vial.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_float(vial.custom_minimum_size.y).is_greater(20.0)
	var panel: InstrumentPanel = auto_free(InstrumentPanel.new())
	assert_str(String(panel.theme_type_variation)).is_equal("HudPanel")


func test_props_stand_around_the_dish_they_were_given() -> void:
	var props: LabProps = auto_free(LabProps.new())
	props.show_for(DishDefs.DISH_COLD, Vector2(900.0, 500.0), 400.0)
	assert_int(props.dish).is_equal(DishDefs.DISH_COLD)
	assert_float(props.dish_radius).is_equal(400.0)
	assert_vector(props.dish_at).is_equal(Vector2(900.0, 500.0))


func test_the_instruments_have_solid_bodies_and_glass_in_front() -> void:
	for dish: int in DishDefs.DISH_COUNT:
		var bodies: LabSolids = _solids(dish, false)
		var glass: LabSolids = _solids(dish, true)
		var note: String = "dish %d" % (dish + 1)
		assert_int(bodies.get_child_count()).override_failure_message(note).is_greater(8)
		# The glass is drawn in every frame, the bodies only once.
		assert_int(glass.get_child_count()).override_failure_message(note).is_less(
			bodies.get_child_count()
		)
		for part: Node in bodies.get_children():
			assert_int((part as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func _solids(dish: int, front: bool) -> LabSolids:
	var solids: LabSolids = auto_free(LabSolids.new())
	solids.size = Vector2(1920.0, 1080.0)
	solids.front = front
	solids.show_for(dish, Vector2(960.0, 540.0), 480.0)
	return solids


func test_every_mutation_has_its_own_drawing() -> void:
	var seen: Dictionary[String, String] = {}
	for def: MutationDef in MutationDefs.all():
		var drawing: String = MutationIcons.STROKES.get(def.id, "")
		assert_str(drawing).override_failure_message("no icon: " + def.id).is_not_empty()
		assert_bool(seen.has(drawing)).override_failure_message("twice: " + def.id).is_false()
		seen[drawing] = def.id
	assert_int(MutationIcons.STROKES.size()).is_equal(MutationDefs.all().size())
