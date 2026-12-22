extends GdUnitTestSuite
## The light of dish 2: lamps, plate shadows, sun blooms, flash marks, light fed rivals.

const C: float = DishGrid.CENTER

var _grid: DishGrid
var _events: SimEvents
var _content: DishContent
var _spec: DishSpec
var _params: RunParams
var _front: CellQueue


func before_test() -> void:
	_grid = DishGrid.new()
	_events = SimEvents.new()
	_content = DishContent.new()
	_params = RunParams.new()
	_front = CellQueue.new(DishGrid.CELLS)
	_spec = DishSpec.new()
	_spec.uv_width = 0.8
	_spec.uv_speed = 0.01
	_spec.uv_burn = 100.0


func _chamber() -> UvChamber:
	return UvChamber.new(_grid, _spec, _params, _content, SimRng.new(3), _events)


func _fill() -> void:
	for cell: int in DishGrid.CELLS:
		_grid.set_mycelium(cell, 0, 0)


func _alive() -> PackedByteArray:
	var alive: PackedByteArray = PackedByteArray()
	alive.resize(_content.node_count())
	alive.fill(1)
	return alive


func _point(angle: float, distance: float) -> Vector2:
	return Vector2(C, C) + Vector2.RIGHT.rotated(angle) * distance


func test_a_dish_without_a_lamp_is_dark_and_quiet() -> void:
	_spec.uv_width = 0.0
	_spec.flash_period = 10
	_fill()
	var chamber: UvChamber = _chamber()
	var full: int = _grid.mycelium_cells
	for tick: int in 50:
		chamber.step(tick, _front, _alive())
	assert_bool(chamber.is_active()).is_false()
	assert_bool(chamber.lit(C + 20.0, C)).is_false()
	assert_int(_grid.mycelium_cells).is_equal(full)
	assert_int(_events.count).is_equal(0)


func test_the_lamp_turns_and_burns_only_inside_its_wedge() -> void:
	_fill()
	var chamber: UvChamber = _chamber()
	var full: int = _grid.mycelium_cells
	var start: float = chamber.angle
	var inside: Vector2 = _point(start, 40.0)
	var outside: Vector2 = _point(start + PI, 40.0)
	assert_bool(chamber.lit(inside.x, inside.y)).is_true()
	assert_bool(chamber.lit(outside.x, outside.y)).is_false()
	for tick: int in 20:
		chamber.step(tick, _front, _alive())
	assert_float(chamber.angle).is_not_equal(start)
	assert_int(_grid.mycelium_cells).is_less(full)
	assert_int(_front.count).is_greater(0)
	assert_int(_grid.kind[DishGrid.index_of(outside.x, outside.y)]).is_equal(DishGrid.MYCELIUM)


func test_a_second_lamp_shines_on_the_other_side() -> void:
	_spec.uv_lamps = 2
	var chamber: UvChamber = _chamber()
	var other: Vector2 = _point(chamber.angle + PI, 40.0)
	assert_bool(chamber.lit(other.x, other.y)).is_true()


func test_melanin_protects_photosynthesis_pays_and_the_lens_narrows() -> void:
	_fill()
	_params.uv_resist = 1.0
	_params.rule_photo = true
	_params.lamp_width = 0.5
	var chamber: UvChamber = _chamber()
	var full: int = _grid.mycelium_cells
	assert_float(chamber.width).is_equal_approx(0.4, 0.001)
	chamber.step(0, _front, _alive())
	assert_int(_grid.mycelium_cells).is_equal(full)
	assert_float(chamber.energy).is_greater(0.0)


func test_burnt_cells_throw_ash_spores_with_the_mutation() -> void:
	_fill()
	_params.rule_ash = true
	var chamber: UvChamber = _chamber()
	var spores: int = 0
	for tick: int in 60:
		chamber.step(tick, _front, _alive())
		spores += chamber.ash.size()
	assert_int(spores).is_greater(0)


func test_plates_throw_a_shadow_away_from_the_lamp() -> void:
	_content.add_shade(C + 30.0, C, 8.0)
	_spec.uv_width = 6.2
	_spec.uv_burn = 4000.0
	_fill()
	var chamber: UvChamber = _chamber()
	chamber.angle = 0.0
	assert_int(chamber.shadow_count()).is_equal(1)
	assert_bool(chamber.in_shadow(C + 60.0, C)).is_true()
	assert_bool(chamber.in_shadow(C + 15.0, C)).is_false()
	assert_bool(chamber.in_shadow(C, C + 60.0)).is_false()
	assert_bool(chamber.lit(C + 60.0, C)).is_false()
	for tick: int in 20:
		chamber.step(tick, _front, _alive())
	assert_int(_grid.count_kind_in_circle(C + 60.0, C, 4.0, DishGrid.EMPTY)).is_equal(0)
	assert_int(_grid.count_kind_in_circle(C, C + 60.0, 4.0, DishGrid.EMPTY)).is_greater(5)
	# The umbra mutation widens the same shadow.
	var narrow: float = chamber.shadow(0).z
	_params.shade_width = 1.8
	assert_float(_chamber().shadow(0).z).is_equal_approx(narrow * 1.8, 0.001)


func test_sun_blooms_open_in_the_light_and_close_again() -> void:
	_content.add_node(C + 40.0, C, 4.0, 55.0, true)
	_content.add_node(C, C + 40.0, 4.0, 5.0)
	var chamber: UvChamber = _chamber()
	chamber.angle = PI
	assert_bool(chamber.is_open(0, 1)).is_false()
	assert_bool(chamber.is_open(1, 1)).is_true()
	chamber.step(1, _front, _alive())
	assert_int(chamber.opened.size()).is_equal(0)
	chamber.angle = 0.0
	chamber.step(2, _front, _alive())
	assert_array(Array(chamber.opened)).is_equal([0])
	assert_int(_events.count_of(SimEvents.Kind.BLOOM)).is_equal(1)
	chamber.angle = PI
	assert_bool(chamber.is_open(0, 2 + UvChamber.BLOOM_TICKS - 1)).is_true()
	assert_bool(chamber.is_open(0, 2 + UvChamber.BLOOM_TICKS)).is_false()


func test_flash_marks_warn_first_and_then_scorch() -> void:
	_spec.uv_burn = 0.0
	_spec.flash_period = 10
	_fill()
	var chamber: UvChamber = _chamber()
	for tick: int in range(1, 11):
		chamber.step(tick, _front, _alive())
	assert_int(_events.count_of(SimEvents.Kind.FLASH_MARK)).is_equal(1)
	assert_bool(chamber.in_flash(chamber.flash_at.x, chamber.flash_at.y)).is_true()
	assert_float(chamber.flash_progress(10)).is_equal(0.0)
	var at: Vector2 = chamber.flash_at
	var full: int = _grid.mycelium_cells
	for tick: int in range(11, 10 + UvChamber.FLASH_WARNING):
		chamber.step(tick, _front, _alive())
	assert_int(_grid.mycelium_cells).is_equal(full)
	chamber.step(10 + UvChamber.FLASH_WARNING, _front, _alive())
	assert_int(_events.count_of(SimEvents.Kind.FLASH)).is_equal(1)
	assert_int(chamber.flash_hits).is_greater(200)
	assert_int(_grid.mycelium_cells).is_equal(full - chamber.flash_hits)
	assert_bool(chamber.in_flash(at.x, at.y)).is_false()


func test_light_fed_rivals_grow_faster_under_the_lamp() -> void:
	_spec.rivals = 1
	_spec.rival_growth = 3.0
	_spec.light_rivals = true
	var sizes: Array[int] = []
	for lit: bool in [true, false]:
		_grid = DishGrid.new()
		_content = DishContent.new()
		_content.add_rival(C + 45.0, C, 5.0)
		var threats: DishThreats = DishThreats.new(_grid, _spec, SimRng.new(9), _events)
		threats.place(_content)
		var chamber: UvChamber = _chamber()
		chamber.angle = 0.0 if lit else PI
		for tick: int in 60:
			threats.step(chamber)
		sizes.append(_grid.rival_cells)
	assert_int(sizes[0]).is_greater(sizes[1])


func _flash_sim(params: RunParams) -> DishSim:
	var spec: DishSpec = DishSpec.new()
	spec.nutrients_small = 0
	spec.nutrients_medium = 0
	spec.goal = 2.0
	spec.uv_width = 0.1
	spec.flash_period = 20
	var sim: DishSim = DishSim.new(spec, params, SimRng.new(6))
	sim.drop_spore(C, C)
	for cell: int in DishGrid.CELLS:
		if sim.grid.kind[cell] == DishGrid.EMPTY and cell % 4 != 0:
			sim.grid.set_mycelium(cell, 0, 0)
	while sim.chamber.flash_tick < 0:
		sim.step()
	return sim


func test_bursting_a_marked_patch_is_an_escape_that_pays() -> void:
	var sim: DishSim = _flash_sim(RunParams.new())
	var before: float = sim.biomass
	sim.events.clear()
	assert_bool(sim.burst(sim.chamber.flash_at.x, sim.chamber.flash_at.y)).is_true()
	assert_int(sim.events.count_of(SimEvents.Kind.ESCAPE)).is_equal(1)
	assert_int(sim.spores.count).is_equal(sim.params.burst_spores + UvChamber.ESCAPE_SPORES)
	assert_float(sim.biomass).is_equal(before + UvChamber.ESCAPE_BIOMASS)


func test_the_capacitor_turns_a_flash_into_a_surge() -> void:
	var params: RunParams = RunParams.new()
	params.rule_capacitor = true
	var sim: DishSim = _flash_sim(params)
	sim.energy = 1.0
	for tick: int in UvChamber.FLASH_WARNING + 1:
		sim.step()
		if sim.chamber.flash_hits > 0:
			break
	assert_float(sim.energy).is_equal(params.energy_max)
	assert_bool(sim.pruner.is_surging()).is_true()


func test_a_covered_bloom_is_eaten_when_the_light_comes() -> void:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_UV, 1), RunParams.new(), SimRng.new(12)
	)
	var bloom: int = sim.content.node_bloom.find(1)
	assert_int(bloom).is_greater_equal(0)
	var at: Vector2 = sim.content.node_position(bloom)
	assert_bool(sim.chamber.in_shadow(at.x, at.y)).is_false()
	sim.drop_spore(C, C)
	for cell: int in sim.grid.cells_in_circle(at.x, at.y, 3.0):
		sim.grid.set_mycelium(cell, 0, 0)
	assert_int(sim.node_alive[bloom]).is_equal(1)
	sim.chamber.angle = (at - Vector2(C, C)).angle()
	sim.step()
	assert_int(sim.node_alive[bloom]).is_equal(0)
	assert_int(sim.events.count_of(SimEvents.Kind.NUTRIENT)).is_greater_equal(1)
