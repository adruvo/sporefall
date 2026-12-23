extends GdUnitTestSuite
## The climax of a run and the beat of the lab: LastStand, LabShifts and the honey that
## FoodStores keeps for a hoarder. What each dish does in it is in stand_assault_test.gd.

const C: float = DishGrid.CENTER


func _sim(params: RunParams = null, spec: DishSpec = null) -> DishSim:
	var plain: DishSpec = DishSpec.new()
	plain.nutrients_small = 0
	plain.nutrients_medium = 0
	var sim: DishSim = DishSim.new(
		spec if spec != null else plain,
		params if params != null else RunParams.new(),
		SimRng.new(11)
	)
	sim.drop_spore(C, C)
	return sim


func _fill(sim: DishSim) -> void:
	for cell: int in DishGrid.CELLS:
		if sim.grid.kind[cell] == DishGrid.EMPTY:
			sim.grid.set_mycelium(cell, 0, 0)


func test_a_dish_that_is_covered_early_has_to_be_held() -> void:
	var sim: DishSim = _sim()
	_fill(sim)
	assert_bool(sim.stand.is_active()).is_false()
	assert_float(sim.stand.progress()).is_equal(0.0)
	assert_bool(sim.stand.step(sim)).is_false()
	assert_bool(sim.stand.is_active()).is_true()
	assert_int(sim.stand.total).is_equal(int(LastStand.MOST_TICKS))
	assert_object(sim.stand.assault).is_not_null()
	# The first tick is done above, the last one ends the loop.
	var ticks: int = 2
	while not sim.stand.step(sim):
		# Nothing is allowed to land here: this is about the ring alone.
		_fill(sim)
		ticks += 1
	assert_int(ticks).is_equal(sim.stand.total)
	assert_float(sim.stand.progress()).is_equal(1.0)
	assert_float(sim.stand.seconds_left()).is_equal(0.0)


func test_the_last_second_is_never_too_late() -> void:
	var sim: DishSim = _sim()
	_fill(sim)
	sim.ticks_left = 2
	assert_bool(sim.stand.step(sim)).is_true()


func test_the_ring_runs_back_while_ground_is_lost_or_a_strain_stands() -> void:
	var sim: DishSim = _sim()
	_fill(sim)
	for tick: int in 10:
		sim.stand.step(sim)
	assert_bool(sim.stand.is_holding).is_true()
	assert_float(sim.stand.held).is_equal(10.0)
	for cell: int in sim.grid.cells_in_circle(C, C, 45.0):
		sim.grid.clear(cell)
	sim.stand.step(sim)
	assert_bool(sim.stand.is_holding).is_false()
	assert_float(sim.stand.held).is_equal_approx(10.0 - LastStand.BACK, 0.001)
	_fill(sim)
	sim.threats.land_strain(C + 30.0, C, 4.0)
	sim.stand.step(sim)
	assert_float(sim.stand.held).is_equal_approx(10.0 - LastStand.BACK * 2.0, 0.001)
	for tick: int in 40:
		sim.stand.step(sim)
	assert_float(sim.stand.held).is_equal(0.0)


func test_an_answered_blow_closes_the_ring_a_little_and_never_too_far() -> void:
	var sim: DishSim = _sim()
	_fill(sim)
	sim.stand.step(sim)
	sim.stand.gain(12.0)
	assert_float(sim.stand.held).is_equal(13.0)
	sim.stand.gain(9999.0)
	assert_float(sim.stand.held).is_equal(float(sim.stand.total))


func test_the_machines_of_the_lab_take_turns_with_breaks() -> void:
	var shifts: LabShifts = LabShifts.new(3, SimRng.new(2))
	assert_bool(shifts.is_active()).is_true()
	assert_int(shifts.current).is_equal(-1)
	var first: int = shifts.coming
	var seen: Dictionary[int, bool] = {}
	var changes: Dictionary[LabShifts.Change, int] = {}
	for tick: int in 3 * (LabShifts.SHIFT_TICKS + LabShifts.PAUSE_TICKS):
		var change: LabShifts.Change = shifts.step(false)
		changes[change] = changes.get(change, 0) + 1
		if change == LabShifts.Change.STARTED:
			if seen.is_empty():
				assert_int(shifts.current).is_equal(first)
			seen[shifts.current] = true
			assert_float(shifts.progress()).is_equal(0.0)
	assert_int(seen.size()).is_equal(3)
	assert_int(changes[LabShifts.Change.ANNOUNCED]).is_equal(3)
	assert_int(changes[LabShifts.Change.ENDED]).is_equal(3)


func test_a_break_lasts_while_something_else_has_the_attention() -> void:
	var shifts: LabShifts = LabShifts.new(3, SimRng.new(2))
	for tick: int in LabShifts.PAUSE_TICKS * 3:
		assert_int(shifts.step(true)).is_equal(LabShifts.Change.NONE)
	assert_int(shifts.current).is_equal(-1)


func test_a_dead_machine_is_skipped_and_the_last_one_leaves_silence() -> void:
	var shifts: LabShifts = LabShifts.new(3, SimRng.new(2))
	while shifts.current < 0:
		shifts.step(false)
	shifts.lose(shifts.current)
	assert_int(shifts.current).is_equal(-1)
	assert_int(shifts.alive()).is_equal(2)
	var left: int = shifts.coming
	shifts.lose(left)
	assert_int(shifts.coming).is_not_equal(left)
	shifts.lose(shifts.coming)
	assert_int(shifts.coming).is_equal(-1)
	for tick: int in 500:
		assert_int(shifts.step(false)).is_equal(LabShifts.Change.NONE)
	assert_bool(LabShifts.new(0, SimRng.new(1)).is_active()).is_false()


func test_only_the_machine_on_shift_has_power() -> void:
	var sim: DishSim = _sim(null, DishDefs.spec(DishDefs.DISH_LAB, 4))
	var hazards: DishHazards = sim.hazards
	var most: int = 0
	for tick: int in 900:
		sim.step()
		var awake: int = int(hazards.chamber.width > 0.0)
		awake += int(hazards.frost.powered) + int(hazards.virus.powered)
		assert_int(awake).is_equal(int(hazards.shifts.current >= 0))
		most = maxi(most, awake)
	assert_int(most).is_equal(1)


func test_a_hoarder_keeps_food_and_a_burst_opens_it() -> void:
	var stores: FoodStores = FoodStores.new()
	stores.keep(Vector2(C, C), 40.0)
	stores.keep(Vector2(C + 60.0, C), 40.0)
	assert_vector(stores.open_near(Vector2(C, C - 30.0), 6.0)).is_equal(Vector2.ZERO)
	var found: Vector2 = stores.open_near(Vector2(C, C), 6.0)
	assert_float(found.x).is_equal(1.0)
	assert_float(found.y).is_equal_approx(40.0 * FoodStores.SECOND_PRICE, 0.01)
	assert_int(stores.opened).is_equal(1)
	assert_int(stores.spots.size()).is_equal(1)
