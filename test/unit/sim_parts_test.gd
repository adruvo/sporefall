extends GdUnitTestSuite
## Small sim classes: events, spores in flight, layout, dish definitions, threats.


func test_sim_events_store_read_and_clear() -> void:
	var events: SimEvents = SimEvents.new()
	events.add(SimEvents.Kind.NUTRIENT, 1.0, 2.0, 30.0, 4.0, 5.0)
	events.add(SimEvents.Kind.DROP, 7.0, 8.0)
	assert_int(events.count).is_equal(2)
	assert_int(events.kind_at(0)).is_equal(SimEvents.Kind.NUTRIENT)
	assert_vector(events.position_at(0)).is_equal(Vector2(1.0, 2.0))
	assert_float(events.value_at(0)).is_equal(30.0)
	assert_vector(events.second_at(0)).is_equal(Vector2(4.0, 5.0))
	assert_int(events.count_of(SimEvents.Kind.DROP)).is_equal(1)
	for index: int in SimEvents.MAX_EVENTS + 20:
		events.add(SimEvents.Kind.BURN, 0.0, 0.0)
	assert_int(events.count).is_equal(SimEvents.MAX_EVENTS)
	events.clear()
	assert_int(events.count).is_equal(0)


func test_spore_cloud_flies_and_lands_inside_the_dish() -> void:
	var cloud: SporeCloud = SporeCloud.new()
	cloud.launch(96.0, 96.0, 0.0, 20.0)
	cloud.launch(96.0, 96.0, 0.0, 5000.0)
	assert_int(cloud.count).is_equal(2)
	assert_vector(cloud.position_of(0)).is_equal(Vector2(96.0, 96.0))
	assert_float(cloud.progress_of(0)).is_equal(0.0)
	assert_bool(DishGrid.inside_dish(cloud.to[1].x, cloud.to[1].y)).is_true()
	var landed: int = 0
	var steps: int = 0
	while cloud.count > 0 and steps < 200:
		steps += 1
		if steps == 3:
			assert_float(cloud.progress_of(0)).is_between(0.05, 0.5)
			assert_float(cloud.position_of(0, 0.5).x).is_greater(96.0)
		landed += cloud.step().size()
	assert_int(landed).is_equal(2)
	assert_int(steps).is_less(60)


func test_dish_defs_tiers_escalate() -> void:
	assert_int(DishDefs.tier_for_runs(0)).is_equal(0)
	assert_int(DishDefs.tier_for_runs(3)).is_equal(1)
	assert_int(DishDefs.tier_for_runs(500)).is_equal(DishDefs.MAX_TIER)
	var first: DishSpec = DishDefs.spec(DishDefs.DISH_AGAR, 0)
	var last: DishSpec = DishDefs.spec(DishDefs.DISH_AGAR, 99)
	assert_int(first.rivals).is_equal(0)
	assert_int(first.antibiotics).is_equal(0)
	assert_int(last.tier).is_equal(DishDefs.MAX_TIER)
	assert_int(last.rivals).is_greater(first.rivals)
	assert_float(last.rival_growth).is_greater(0.0)
	assert_float(first.uv_width).is_equal(0.0)
	var uv: DishSpec = DishDefs.spec(DishDefs.DISH_UV, 1)
	assert_float(uv.uv_width).is_greater(0.0)
	assert_float(uv.uv_burn).is_greater(0.0)
	assert_int(DishDefs.spec(77, -3).dish).is_equal(DishDefs.DISH_COUNT - 1)
	assert_str(DishDefs.name_key(0)).is_equal("DISH_NAME_0")
	assert_str(DishDefs.tier_news_key(1, 2)).is_equal("NEWS_1_2")


func test_layout_is_deterministic_and_keeps_everything_in_the_dish() -> void:
	var spec: DishSpec = DishDefs.spec(DishDefs.DISH_AGAR, 4)
	var a: DishContent = DishLayout.build(spec, 3, SimRng.new(9))
	var b: DishContent = DishLayout.build(spec, 3, SimRng.new(9))
	var c: DishContent = DishLayout.build(spec, 3, SimRng.new(10))
	assert_bool(a.node_x == b.node_x and a.rival_y == b.rival_y).is_true()
	assert_bool(a.node_x == c.node_x).is_false()
	var expected: int = spec.nutrients_small + spec.nutrients_medium + spec.nutrients_large
	assert_int(a.node_count()).is_equal(expected + spec.crystals + 3)
	assert_int(a.rival_count()).is_equal(spec.rivals)
	assert_int(a.antibiotic_count()).is_equal(spec.antibiotics)
	for node: int in a.node_count():
		assert_bool(DishGrid.inside_dish(a.node_x[node], a.node_y[node])).is_true()
		assert_float(a.node_value[node]).is_greater(0.0)
	var empty: DishContent = DishLayout.build(DishDefs.spec(0, 0), -5, SimRng.new(1))
	assert_int(empty.rival_count()).is_equal(0)


func _threats(spec: DishSpec, seed_value: int = 3) -> Array:
	var grid: DishGrid = DishGrid.new()
	var events: SimEvents = SimEvents.new()
	var rng: SimRng = SimRng.new(seed_value)
	var threats: DishThreats = DishThreats.new(grid, spec, rng, events)
	threats.place(DishLayout.build(spec, 0, rng))
	return [grid, threats, events]


func test_threats_place_rivals_with_a_tough_core_and_antibiotics() -> void:
	var parts: Array = _threats(DishDefs.spec(DishDefs.DISH_AGAR, 3))
	var grid: DishGrid = parts[0]
	var threats: DishThreats = parts[1]
	assert_int(threats.colony_count()).is_equal(2)
	assert_int(threats.colonies_alive).is_equal(2)
	assert_int(grid.rival_cells).is_greater(100)
	assert_int(threats.colony_cells(1)).is_greater(50)
	var core: Vector2 = threats.core_position(1)
	var core_cell: int = DishGrid.index_of(core.x, core.y)
	assert_bool(threats.is_core(core_cell)).is_true()
	assert_float(threats.toughness(core_cell)).is_equal(DishThreats.CORE_TOUGHNESS)
	var rim_cell: int = DishGrid.index_of(core.x + 4.0, core.y)
	assert_int(grid.kind[rim_cell]).is_equal(DishGrid.RIVAL)
	assert_float(threats.toughness(rim_cell)).is_equal(DishThreats.CELL_TOUGHNESS)
	assert_bool(threats.is_core(DishGrid.index_of(96.0, 96.0))).is_false()
	assert_bool(grid.kind.has(DishGrid.ANTIBIOTIC)).is_true()
	assert_float(threats.toughness(grid.kind.find(DishGrid.ANTIBIOTIC))).is_equal(
		DishThreats.ANTIBIOTIC_TOUGHNESS
	)
	assert_bool(threats.is_colony_alive(0)).is_false()
	assert_bool(threats.is_colony_alive(9)).is_false()


func test_rivals_grow_up_to_their_cap_and_bite_mycelium() -> void:
	var spec: DishSpec = DishDefs.spec(DishDefs.DISH_AGAR, 4)
	spec.rival_growth = 6.0
	spec.rival_bite = 1.0
	var parts: Array = _threats(spec)
	var grid: DishGrid = parts[0]
	var threats: DishThreats = parts[1]
	var core: Vector2 = threats.core_position(1)
	for cell: int in grid.cells_in_circle(core.x, core.y, 14.0):
		if grid.kind[cell] == DishGrid.EMPTY:
			grid.set_mycelium(cell, 0, 0)
	var mycelium_before: int = grid.mycelium_cells
	var rivals_before: int = grid.rival_cells
	var front: CellQueue = CellQueue.new(DishGrid.CELLS)
	for tick: int in 3000:
		threats.step(front)
	assert_int(grid.rival_cells).is_greater(rivals_before)
	assert_int(grid.mycelium_cells).is_less(mycelium_before)
	var cap: int = int(float(grid.dish_cells) * DishThreats.COLONY_CAP_SHARE)
	for colony: int in range(1, threats.colony_count() + 1):
		assert_int(threats.colony_cells(colony)).is_less_equal(cap + 1)


func test_kill_colony_clears_or_joins() -> void:
	var parts: Array = _threats(DishDefs.spec(DishDefs.DISH_AGAR, 3))
	var grid: DishGrid = parts[0]
	var threats: DishThreats = parts[1]
	var before: int = grid.rival_cells
	var first: int = threats.colony_cells(1)
	threats.cell_taken(1)
	assert_int(threats.colony_cells(1)).is_equal(first - 1)
	threats.cell_taken(99)
	var cleared: PackedInt32Array = threats.kill_colony(1, false, 10)
	assert_int(cleared.size()).is_equal(first)
	assert_int(grid.rival_cells).is_equal(before - first)
	assert_int(grid.mycelium_cells).is_equal(0)
	assert_int(threats.kill_colony(1, false, 10).size()).is_equal(0)
	var joined: PackedInt32Array = threats.kill_colony(2, true, 10)
	assert_int(grid.mycelium_cells).is_equal(joined.size())
	assert_int(grid.tex_b[joined[0] * 4 + 2]).is_equal(255)
	assert_int(threats.colonies_alive).is_equal(0)
	assert_int(grid.rival_cells).is_equal(0)


func test_uv_lamp_turns_and_burns_only_inside_its_wedge() -> void:
	var spec: DishSpec = DishDefs.spec(DishDefs.DISH_UV, 0)
	spec.rivals = 0
	spec.antibiotics = 0
	var parts: Array = _threats(spec)
	var grid: DishGrid = parts[0]
	var threats: DishThreats = parts[1]
	for cell: int in DishGrid.CELLS:
		grid.set_mycelium(cell, 0, 0)
	var full: int = grid.mycelium_cells
	var start_angle: float = threats.uv_angle
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var inside: Vector2 = middle + Vector2.RIGHT.rotated(start_angle) * 40.0
	var outside: Vector2 = middle + Vector2.RIGHT.rotated(start_angle + PI) * 40.0
	assert_bool(threats.in_uv(inside.x, inside.y)).is_true()
	assert_bool(threats.in_uv(outside.x, outside.y)).is_false()
	var front: CellQueue = CellQueue.new(DishGrid.CELLS)
	for tick: int in 20:
		threats.step(front)
	assert_float(threats.uv_angle).is_not_equal(start_angle)
	assert_int(grid.mycelium_cells).is_less(full)
	assert_int(front.count).is_greater(0)
	assert_int(grid.kind[DishGrid.index_of(outside.x, outside.y)]).is_equal(DishGrid.MYCELIUM)
	threats.uv_resist = 1.0
	var held: int = grid.mycelium_cells
	for tick: int in 20:
		threats.step(front)
	assert_int(grid.mycelium_cells).is_equal(held)
	var dark: Array = _threats(DishDefs.spec(DishDefs.DISH_AGAR, 0))
	var dark_threats: DishThreats = dark[1]
	assert_bool(dark_threats.in_uv(100.0, 96.0)).is_false()
