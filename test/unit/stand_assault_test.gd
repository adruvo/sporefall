extends GdUnitTestSuite
## Every dish fights back in its own way (StandAssault): the blow lands on a colony that does
## nothing, and the one verb of the dish answers it. StandQueen, StandFlashes, StandGlaciers,
## StandSchool, StandPlague, StandRestart, and BarrenGround, the wound that some of them leave.

const C: float = DishGrid.CENTER


## A dish without food in which the colony has just covered everything.
func _taken(dish: int, params: RunParams = RunParams.new()) -> DishSim:
	var spec: DishSpec = DishDefs.spec(dish, DishDefs.MAX_TIER)
	spec.strain_drops = 0
	var sim: DishSim = DishSim.new(spec, params, SimRng.new(5))
	for cell: int in DishGrid.CELLS:
		sim.grid.clear(cell)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(1))
	var spot: Vector2 = bot.choose_drop(sim)
	sim.drop_spore(spot.x, spot.y)
	_cover(sim)
	sim.stand.step(sim)
	assert_bool(sim.stand.is_active()).is_true()
	return sim


func _cover(sim: DishSim) -> void:
	for cell: int in DishGrid.CELLS:
		if sim.grid.kind[cell] == DishGrid.EMPTY:
			sim.grid.set_mycelium(cell, 0, 0)


## Steps only the assault: the mat stands still, so every lost cell is a blow.
func _wait(sim: DishSim, ticks: int) -> void:
	for tick: int in ticks:
		sim.ticks += 1
		sim.stand.assault.step(sim)


func _wait_for_warning(sim: DishSim) -> void:
	for tick: int in 200:
		if not sim.stand.assault.warnings(sim).is_empty():
			return
		_wait(sim, 1)
	fail("no blow was announced")


func test_every_dish_has_an_assault_of_its_own() -> void:
	var seen: Dictionary[String, bool] = {}
	for dish: int in DishDefs.DISH_COUNT:
		var sim: DishSim = _taken(dish)
		var assault: StandAssault = sim.stand.assault
		var script: GDScript = assault.get_script()
		seen[script.resource_path] = true
		assert_float(assault.force).is_equal(1.0)
		assert_int(assault.waves).is_equal(0)
		_wait(sim, StandAssault.FIRST_WAVE + 1)
		assert_int(assault.waves).is_equal(1)
		assert_int(sim.events.count_of(SimEvents.Kind.STAND_MARK)).is_greater_equal(1)
	assert_int(seen.size()).is_equal(DishDefs.DISH_COUNT)


func test_a_short_stand_is_a_weak_one() -> void:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_UV, 0), RunParams.new(), SimRng.new(5)
	)
	var weak: StandAssault = StandAssault.for_dish(DishDefs.DISH_UV, SimRng.new(2))
	weak.begin(sim, 0.2)
	assert_float(weak.force).is_equal_approx(0.2, 0.001)
	_cover(sim)
	for tick: int in StandAssault.FIRST_WAVE + 1:
		sim.ticks += 1
		weak.step(sim)
	assert_int(weak.warnings(sim).size()).is_equal(1)


func test_the_queen_eats_until_a_burst_throws_her_back() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_AGAR)
	var queen: StandQueen = sim.stand.assault as StandQueen
	_wait_for_warning(sim)
	_wait(sim, StandQueen.WARNING + 2)
	assert_int(queen.colony).is_greater(0)
	# She is no strain the ring waits for, and no burst or tip kills her.
	assert_int(sim.threats.strains_alive).is_equal(0)
	assert_vector(queen.pull_spot()).is_equal(queen.at)
	for tick: int in 60:
		sim.ticks += 1
		sim.threats.step(sim.chamber)
		queen.step(sim)
	var grown: int = sim.threats.colony_cells(queen.colony)
	assert_int(grown).is_greater(600)
	sim.burst_ready_tick = 0
	var spots: PackedVector2Array = queen.burst_spots(sim)
	if spots.is_empty():
		sim.kill_colony(queen.colony)
	else:
		assert_bool(sim.burst(spots[0].x, spots[0].y)).is_true()
	assert_int(sim.threats.colony_cells(queen.colony)).is_less(200)
	assert_bool(sim.threats.is_colony_alive(queen.colony)).is_true()
	assert_bool(queen.is_stunned(sim.ticks)).is_true()
	assert_int(queen.parried).is_equal(1)
	assert_bool(queen.shields(sim, queen.colony)).is_true()
	assert_int(queen.parried).is_equal(1)


func test_a_flash_leaves_barren_gel_unless_its_mark_is_burst() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_UV)
	var storm: StandFlashes = sim.stand.assault as StandFlashes
	assert_bool(sim.chamber.storm).is_true()
	_wait_for_warning(sim)
	var marks: int = storm.spots.size()
	assert_int(marks).is_greater_equal(2)
	var saved: Vector2 = storm.burst_spots(sim)[0]
	assert_int(storm.blast(sim, saved.x, saved.y)).is_equal(UvChamber.ESCAPE_SPORES)
	assert_int(storm.spots.size()).is_equal(marks - 1)
	assert_int(storm.parried).is_equal(1)
	var hit: Vector2 = storm.spots[0]
	_wait(sim, StandFlashes.WARNING + StandFlashes.STEP * StandFlashes.MOST)
	assert_int(storm.landed).is_equal(marks - 1)
	assert_int(sim.grid.kind[DishGrid.index_of(hit.x, hit.y)]).is_equal(DishGrid.SCAB)
	assert_int(sim.grid.kind[DishGrid.index_of(saved.x, saved.y)]).is_equal(DishGrid.MYCELIUM)


func test_a_glacier_reaches_the_middle_unless_its_head_is_broken() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_COLD)
	var ice: StandGlaciers = sim.stand.assault as StandGlaciers
	assert_bool(sim.hazards.frost.glaciers).is_true()
	_wait_for_warning(sim)
	_wait(sim, 60)
	var before: int = sim.hazards.frost.ice_cells
	assert_int(before).is_greater(200)
	var count: int = ice.angles.size()
	var spots: PackedVector2Array = ice.burst_spots(sim)
	assert_int(spots.size()).is_greater(0)
	assert_int(ice.blast(sim, spots[0].x, spots[0].y)).is_greater(0)
	assert_int(ice.angles.size()).is_less(count)
	assert_int(sim.hazards.frost.ice_cells).is_less(before)
	_wait(sim, 160)
	assert_int(ice.landed).is_greater(0)


func test_one_stroke_ends_a_school() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_REACTOR)
	var assault: StandSchool = sim.stand.assault as StandSchool
	_wait(sim, StandAssault.FIRST_WAVE + 60)
	assert_int(assault.schools.size()).is_equal(1)
	assert_int(assault.ground.count()).is_greater(100)
	assert_int(assault.schools[0].size).is_equal(StandSchool.LEAST + StandSchool.MORE)
	var line: PackedVector2Array = assault.stroke()
	assert_int(line.size()).is_equal(2)
	assault.slash(sim, line[0], line[1])
	assert_int(assault.schools.size()).is_equal(0)
	assert_int(assault.parried).is_equal(1)
	assert_int(sim.hazards.stream.kills).is_equal(StandSchool.LEAST + StandSchool.MORE)
	assert_int(assault.stroke().size()).is_equal(0)


func test_the_plague_is_stopped_at_the_needle() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_BLOOD)
	var plague: StandPlague = sim.stand.assault as StandPlague
	_wait_for_warning(sim)
	assert_int(plague.spots.size()).is_equal(StandPlague.MOST)
	var first: Vector2 = plague.spots[0]
	assert_int(plague.blast(sim, first.x, first.y)).is_equal(DishHazards.CURE_SPORES)
	assert_int(plague.spots.size()).is_equal(1)
	assert_int(sim.hazards.virus.sick_cells).is_equal(0)
	_wait(sim, StandPlague.WARNING + StandPlague.STEP + 2)
	assert_int(plague.landed).is_equal(1)
	assert_int(sim.hazards.virus.sick_cells).is_greater(10)
	# Too late for the needle, not too late for the patch around it.
	assert_int(plague.burst_spots(sim).size()).is_equal(1)


func test_a_socket_that_starts_again_is_choked_by_a_held_pull() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_LAB)
	var restart: StandRestart = sim.stand.assault as StandRestart
	assert_int(sim.hazards.shifts.current).is_equal(-1)
	_wait_for_warning(sim)
	var spot: Vector2 = restart.pull_spot()
	var socket: int = restart.socket_at(spot)
	assert_bool(restart.is_loading(socket)).is_true()
	sim.set_steer(true, spot.x, spot.y)
	_wait(sim, 60)
	assert_bool(restart.is_loading(socket)).is_false()
	assert_int(restart.parried).is_equal(1)
	sim.set_steer(false, 0.0, 0.0)
	var cells: int = sim.grid.mycelium_cells
	_wait(sim, StandRestart.LOAD_TICKS + StandRestart.STEP)
	assert_int(restart.landed).is_greater(0)
	assert_int(sim.grid.mycelium_cells).is_less(cells)


func test_barren_ground_opens_again_by_itself() -> void:
	var sim: DishSim = _taken(DishDefs.DISH_AGAR)
	var ground: BarrenGround = BarrenGround.new()
	var cells: PackedInt32Array = sim.grid.cells_in_circle(C, C, 6.0)
	assert_int(ground.scorch(sim, cells, 50, 0.0, SimRng.new(1))).is_equal(cells.size())
	assert_int(ground.count()).is_equal(cells.size())
	assert_int(sim.grid.kind[cells[0]]).is_equal(DishGrid.SCAB)
	# Nothing can be burnt twice.
	assert_int(ground.scorch(sim, cells, 50, 0.0, SimRng.new(1))).is_equal(0)
	sim.ticks += 40
	ground.step(sim)
	assert_int(ground.count()).is_equal(cells.size())
	sim.ticks += 40
	ground.step(sim)
	assert_int(ground.count()).is_equal(0)
	assert_int(sim.grid.kind[cells[0]]).is_equal(DishGrid.EMPTY)
