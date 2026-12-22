extends GdUnitTestSuite
## What keeps the last runs awake: the mat that dozes off without a hand, and the resistant
## strains that the lab drops on a strong colony.

const C: float = DishGrid.CENTER


func _bare(params: RunParams = null) -> DishSim:
	var spec: DishSpec = DishSpec.new()
	spec.nutrients_small = 0
	spec.nutrients_medium = 0
	var used: RunParams = params if params != null else RunParams.new()
	var sim: DishSim = DishSim.new(spec, used, SimRng.new(11))
	sim.drop_spore(C, C)
	return sim


func _fill(sim: DishSim, x: float, y: float, radius: float) -> void:
	for cell: int in sim.grid.cells_in_circle(x, y, radius):
		if sim.grid.kind[cell] == DishGrid.EMPTY:
			sim.grid.set_mycelium(cell, 0, 0)


func test_a_small_mat_grows_by_itself_and_a_large_one_needs_a_hand() -> void:
	var drive: Drive = Drive.new(4.0)
	assert_float(drive.temper(3.0)).is_equal(3.0)
	assert_bool(drive.is_held_back).is_false()
	assert_float(drive.temper(20.0)).is_equal_approx(4.0, 0.001)
	assert_bool(drive.is_held_back).is_true()
	drive.wake(1.0)
	assert_float(drive.temper(20.0)).is_equal_approx(20.0, 0.001)
	assert_bool(drive.is_held_back).is_false()


func test_the_mat_stays_awake_for_a_moment_and_then_dozes_off() -> void:
	var drive: Drive = Drive.new(4.0)
	drive.wake(1.0)
	for tick: int in Drive.HOLD_TICKS:
		drive.step()
	assert_float(drive.level).is_equal(1.0)
	for tick: int in int(Drive.FADE_TICKS) + 2:
		drive.step()
	assert_float(drive.level).is_equal(0.0)


func test_pulling_wakes_the_mat_only_so_far_and_a_shepherd_all_the_way() -> void:
	var drive: Drive = Drive.new(4.0)
	for tick: int in 200:
		drive.pull()
	assert_float(drive.level).is_equal_approx(Drive.PULL_TOP, 0.001)
	drive.pull_top = MutationRules.params({"shepherd": 1}).pull_top
	for tick: int in 200:
		drive.pull()
	assert_float(drive.level).is_equal_approx(1.0, 0.001)


func test_thin_gel_slows_even_a_mat_that_is_awake() -> void:
	var drive: Drive = Drive.new(4.0, 0.5)
	drive.wake(1.0)
	assert_float(drive.temper(20.0)).is_equal_approx(12.0, 0.001)


func test_a_drop_is_announced_and_a_burst_on_the_mark_catches_it() -> void:
	var sim: DishSim = _bare()
	_fill(sim, C, C, 70.0)
	sim.spec.strain_drops = 1
	var drops: StrainDrops = sim.hazards.drops
	assert_int(drops.marks().size()).is_equal(1)
	drops.step(10, true, sim.threats)
	assert_bool(drops.is_marked()).is_false()
	drops.step(10, false, sim.threats)
	assert_bool(drops.is_marked()).is_true()
	assert_float(drops.progress(10)).is_equal(0.0)
	assert_float(drops.progress(10 + StrainDrops.WARNING)).is_equal(1.0)
	assert_bool(drops.catch_at(drops.mark_at.x + 60.0, drops.mark_at.y, 4.0)).is_false()
	assert_bool(drops.catch_at(drops.mark_at.x, drops.mark_at.y, 4.0)).is_true()
	assert_int(drops.caught).is_equal(1)
	assert_int(sim.threats.strains_alive).is_equal(0)


func test_a_drop_nobody_catches_lands_as_a_strain_and_holds_the_dish() -> void:
	var sim: DishSim = _bare()
	_fill(sim, C, C, 70.0)
	sim.spec.strain_drops = 1
	var drops: StrainDrops = sim.hazards.drops
	drops.step(0, false, sim.threats)
	drops.step(StrainDrops.WARNING, false, sim.threats)
	assert_int(sim.threats.strains_alive).is_equal(1)
	assert_int(sim.threats.strain_near(drops.mark_at.x, drops.mark_at.y, 3.0)).is_equal(1)
	assert_bool(sim.threats.is_strain(1)).is_true()
	_fill(sim, C, C, DishGrid.RADIUS)
	sim.step()
	assert_bool(sim.consumed).is_false()
	sim.kill_colony(1)
	assert_int(sim.threats.strains_alive).is_equal(0)


func test_only_pulled_tips_get_into_the_core_of_a_strain() -> void:
	var sim: DishSim = _bare()
	sim.threats.land_strain(C + 30.0, C, 6.0)
	var core: int = DishGrid.index_of(C + 30.0, C)
	assert_float(sim.threats.grip(core, 1.0)).is_equal(0.0)
	assert_float(sim.threats.grip(core, DishThreats.TIPS_PULLED)).is_greater(1.0)


func test_the_blade_cuts_a_strain_loose_from_its_core() -> void:
	var sim: DishSim = _bare()
	sim.threats.land_strain(C + 30.0, C, 9.0)
	var before: int = sim.threats.colony_cells(1)
	var freed: PackedInt32Array = sim.threats.sever(
		Vector2(C + 34.0, C - 14.0), Vector2(C + 34.0, C + 14.0), 1.0
	)
	assert_int(freed.size()).is_greater(20)
	assert_int(sim.threats.colony_cells(1)).is_equal(before - freed.size())
	assert_bool(sim.threats.is_colony_alive(1)).is_true()


func test_a_spore_roots_where_it_lands() -> void:
	var sim: DishSim = _bare()
	SporeLanding.land(sim, Vector2(C + 40.0, C), false)
	assert_int(sim.grid.kind[DishGrid.index_of(C + 40.0, C)]).is_equal(DishGrid.MYCELIUM)
	sim.threats.land_strain(C - 40.0, C, 6.0)
	SporeLanding.land(sim, Vector2(C - 40.0, C), true)
	assert_int(sim.grid.kind[DishGrid.index_of(C - 40.0, C)]).is_equal(DishGrid.MYCELIUM)
