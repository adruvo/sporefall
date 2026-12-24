extends GdUnitTestSuite
## What lets a player read a full dish at a glance: ThreatPools, in which the mat gives up its
## light, HintLine, which never lies over the dish or its ring, and the lines in the web that
## say which hand a side of a fork is made for.

const C: float = DishGrid.CENTER
const SCREENS: Array[Vector2] = [
	Vector2(1920.0, 1080.0), Vector2(1920.0, 1200.0), Vector2(2400.0, 1080.0)
]


func after_test() -> void:
	TranslationServer.set_locale("en")
	Juice.reduced_motion = false


func _sim() -> DishSim:
	var spec: DishSpec = DishSpec.new()
	spec.nutrients_small = 0
	spec.nutrients_medium = 0
	var sim: DishSim = DishSim.new(spec, RunParams.new(), SimRng.new(3))
	sim.drop_spore(C, C)
	return sim


func test_a_strain_pushes_the_light_of_the_mat_away_and_gives_it_back() -> void:
	var sim: DishSim = _sim()
	var pools: ThreatPools = ThreatPools.new()
	assert_int(pools.update(sim, 0.1).size()).is_equal(0)
	sim.threats.land_strain(C + 30.0, C, 4.0)
	assert_int(ThreatPools.threats_of(sim).size()).is_equal(1)
	var first: Vector4 = pools.update(sim, 0.1)[0]
	assert_float(first.x).is_equal_approx(30.0 / C, 0.03)
	assert_float(first.w).is_between(0.05, 0.6)
	for frame: int in 20:
		pools.update(sim, 0.1)
	assert_float(pools.update(sim, 0.1)[0].w).is_equal(1.0)
	assert_int(pools.count()).is_equal(1)
	sim.kill_colony(1)
	assert_float(pools.update(sim, 0.1)[0].w).is_less(1.0)
	for frame: int in 20:
		pools.update(sim, 0.1)
	assert_int(pools.count()).is_equal(0)


func test_there_are_never_more_pools_than_the_shader_takes() -> void:
	var sim: DishSim = _sim()
	for index: int in ThreatPools.MOST + 4:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(index) / 16.0) * 60.0
		sim.threats.land_strain(C + out.x, C + out.y, 2.0)
	var pools: ThreatPools = ThreatPools.new()
	assert_int(pools.update(sim, 0.1).size()).is_less_equal(ThreatPools.MOST)
	pools.reset()
	assert_int(pools.count()).is_equal(0)


func test_no_hint_ever_touches_the_ring_of_the_dish() -> void:
	Juice.reduced_motion = true
	for locale: String in ["en", "sk"]:
		TranslationServer.set_locale(locale)
		for screen: Vector2 in SCREENS:
			var line: HintLine = _line(screen)
			var dish_at: Vector2 = screen * 0.5
			var radius: float = 1080.0 * 0.435
			for blocked: float in [0.0, 330.0]:
				line.set_dish(dish_at, radius)
				line.blocked = blocked
				for key: String in _hint_keys():
					line.show_key(key)
					var box: Rect2 = line.box()
					var note: String = "%s %s %s: %s" % [locale, screen, key, box]
					var nearest: Vector2 = dish_at.clamp(box.position, box.end)
					(
						assert_float(nearest.distance_to(dish_at))
						. override_failure_message(note)
						. is_greater(radius * 1.05)
					)
					(
						assert_bool(Rect2(Vector2.ZERO, screen).encloses(box))
						. override_failure_message(note)
						. is_true()
					)
			line.show_key("", true)
			assert_str(line.key()).is_empty()


func _line(screen: Vector2) -> HintLine:
	var room: Control = auto_free(Control.new())
	room.theme = ThemeBuilder.build()
	add_child(room)
	room.size = screen
	var line: HintLine = HintLine.new()
	room.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	line.size = screen
	return line


func _hint_keys() -> PackedStringArray:
	var keys: PackedStringArray = [
		"HINT_DROP",
		"HINT_STEER",
		"HINT_BURST",
		"HINT_PRUNE",
		"HINT_RIVAL",
		"HINT_SWIMMER",
		"HINT_NEEDLE",
		"HINT_ICE",
		"HINT_SOCKET",
		"HINT_STRAIN_MARK",
		"HINT_STRAIN",
		"HINT_ASLEEP",
		"HINT_LINGER",
	]
	for dish: int in DishDefs.DISH_COUNT:
		keys.append("HINT_STAND_%d" % dish)
	return keys


func test_every_side_of_a_fork_says_who_it_is_for() -> void:
	for def: MutationDef in MutationDefs.all():
		if not def.is_fork():
			continue
		for locale: String in ["en", "sk"]:
			TranslationServer.set_locale(locale)
			assert_str(tr(def.made_for_key())).is_not_equal(def.made_for_key())
