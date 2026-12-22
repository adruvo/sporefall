extends GdUnitTestSuite
## The rules and enemies of dishes 3 to 6: frost, current, virus and the power lines.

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
	_spec = DishSpec.new()
	_front = CellQueue.new(DishGrid.CELLS)


func _fill() -> void:
	for cell: int in DishGrid.CELLS:
		_grid.set_mycelium(cell, 0, 0)


func _count(kind: SimEvents.Kind) -> int:
	var total: int = 0
	for index: int in _events.count:
		total += 1 if _events.kind_at(index) == kind else 0
	return total


func _frost() -> FrostField:
	return FrostField.new(_grid, _spec, _params, SimRng.new(4), _events)


func _virus() -> VirusFront:
	return VirusFront.new(_grid, _spec, _params, SimRng.new(4), _events)


func _stream() -> StreamField:
	return StreamField.new(_grid, _spec, _params, _content, SimRng.new(4), _events)


func test_a_plain_dish_has_no_hazards() -> void:
	_fill()
	var frost: FrostField = _frost()
	var stream: StreamField = _stream()
	var virus: VirusFront = _virus()
	var full: int = _grid.mycelium_cells
	for tick: int in 60:
		frost.step(tick, _front)
		stream.step(tick, _front)
		virus.step(tick, _front)
	assert_float(frost.pace(C + 80.0, C)).is_equal(1.0)
	assert_vector(stream.at(C + 40.0, C)).is_equal(Vector2.ZERO)
	assert_vector(stream.carry(Vector2(C, C), Vector2(C + 20.0, C))).is_equal(Vector2(C + 20.0, C))
	assert_bool(virus.is_running()).is_false()
	assert_int(_grid.mycelium_cells).is_equal(full)
	assert_int(_events.count).is_equal(0)


func test_growth_is_fast_at_the_warm_coil_and_slow_in_the_cold() -> void:
	_spec.cold = 0.7
	_spec.coil_radius = 30.0
	var frost: FrostField = _frost()
	assert_int(frost.warm_coil(0)).is_equal(0)
	assert_float(frost.pace(frost.coil_x[0], frost.coil_y[0])).is_equal_approx(1.0, 0.01)
	assert_float(frost.pace(frost.coil_x[1], frost.coil_y[1])).is_equal_approx(0.3, 0.05)
	# The turn moves on: the second coil warms up and the first one cools down.
	for tick: int in range(_spec.coil_ticks, _spec.coil_ticks + FrostField.FADE_TICKS + 2):
		frost.step(tick, _front)
	assert_float(frost.heat[0]).is_equal(0.0)
	assert_float(frost.heat[1]).is_equal(1.0)
	_params.cold_share = 0.5
	assert_float(frost.pace(frost.coil_x[0], frost.coil_y[0])).is_equal_approx(0.65, 0.05)
	frost.powered = false
	assert_float(frost.pace(C + 85.0, C)).is_equal(1.0)


func test_ice_grows_from_the_rim_and_a_burst_shatters_it() -> void:
	_spec.cold = 0.7
	_spec.coil_radius = 20.0
	_spec.ice_growth = 4.0
	_spec.ice_seeds = 3
	_fill()
	var frost: FrostField = _frost()
	for tick: int in 300:
		_grid.now = tick
		frost.step(tick, _front)
	assert_int(frost.ice_cells).is_greater(60)
	assert_int(_count(SimEvents.Kind.ICE_SEED)).is_greater(0)
	var icy: int = _grid.kind.find(DishGrid.ICE)
	var at: Vector2 = DishGrid.cell_center(icy)
	var before: int = frost.ice_cells
	assert_int(frost.shatter(at.x, at.y, 8.0, _front)).is_greater(0)
	assert_int(frost.ice_cells).is_less(before)
	assert_int(_grid.kind[icy]).is_equal(DishGrid.EMPTY)
	assert_int(_count(SimEvents.Kind.ICE_BREAK)).is_equal(1)
	# Without power everything thaws.
	frost.powered = false
	for tick: int in range(300, 1500):
		frost.step(tick, _front)
	assert_int(frost.ice_cells).is_less(before / 4)


func test_old_wood_is_never_buried() -> void:
	_spec.cold = 0.7
	_spec.coil_radius = 20.0
	_spec.ice_growth = 4.0
	_spec.ice_seeds = 3
	_params.rule_old_wood = true
	_fill()
	var full: int = _grid.mycelium_cells
	var frost: FrostField = _frost()
	for tick: int in range(400, 700):
		_grid.now = tick
		frost.step(tick, _front)
	# Only the seeds at the very rim take hold.
	assert_int(full - _grid.mycelium_cells).is_less(40)


func test_the_current_turns_and_carries_spores() -> void:
	_spec.stream = 0.2
	_spec.pump_period = 100
	var stream: StreamField = _stream()
	var push: Vector2 = stream.at(C + 44.0, C)
	assert_float(absf(push.y)).is_equal_approx(0.2, 0.01)
	assert_float(push.x).is_equal_approx(0.0, 0.001)
	assert_vector(stream.at(C, C)).is_equal(Vector2.ZERO)
	var landed: Vector2 = stream.carry(Vector2(C + 20.0, C), Vector2(C + 50.0, C))
	assert_float(landed.distance_to(Vector2(C, C))).is_equal_approx(50.0, 0.1)
	assert_float(signf(landed.y - C)).is_equal(signf(push.y))
	for tick: int in range(1, 160):
		stream.step(tick, _front)
	assert_float(stream.flow).is_equal_approx(-signf(push.y), 0.01)
	assert_int(_count(SimEvents.Kind.PUMP)).is_equal(1)


func test_food_drifts_on_its_ring_into_the_colony_and_is_fed_again() -> void:
	_spec.stream = 0.2
	_spec.feed_period = 10
	_content.add_node(C + 50.0, C, 2.0, 5.0)
	_grid.node_at[DishGrid.index_of(C + 50.0, C)] = 1
	var stream: StreamField = _stream()
	var alive: PackedByteArray = [1]
	assert_int(stream.drift(3, alive).size()).is_equal(0)
	assert_float(_content.node_position(0).distance_to(Vector2(C, C))).is_equal_approx(50.0, 0.1)
	assert_float(absf(_content.node_y[0] - C)).is_greater(0.3)
	_fill()
	var caught: PackedInt32Array = stream.drift(6, alive)
	assert_int(caught.size()).is_equal(2)
	assert_int(caught[0]).is_equal(0)
	alive[0] = 0
	assert_int(stream.feed(10, alive)).is_equal(0)
	assert_int(_count(SimEvents.Kind.FEED)).is_equal(1)


func test_a_swimmer_grazes_until_a_swipe_hits_it_and_comes_back() -> void:
	_spec.stream = 0.2
	_spec.swimmers = 1
	_spec.swimmer_bite = 1.0
	_spec.swimmer_rest = 100
	_fill()
	var full: int = _grid.mycelium_cells
	var stream: StreamField = _stream()
	for tick: int in 220:
		stream.step(tick, _front)
	assert_int(stream.swimmers_alive()).is_equal(1)
	assert_int(_grid.mycelium_cells).is_less(full - 50)
	var at: Vector2 = Vector2(stream.swimmer_x[0], stream.swimmer_y[0])
	assert_int(stream.strike(at + Vector2(30, 0), at + Vector2(40, 0), 4.0, 220).size()).is_equal(0)
	assert_int(stream.strike(at - Vector2(9, 0), at + Vector2(9, 0), 4.0, 220).size()).is_equal(1)
	assert_int(stream.kills).is_equal(1)
	assert_int(stream.swimmers_alive()).is_equal(0)
	for tick: int in range(220, 330):
		stream.step(tick, _front)
	assert_int(stream.swimmers_alive()).is_equal(1)


func _outbreak(ticks: int) -> VirusFront:
	_spec.virus_period = 30
	_spec.virus_reach = 20
	_fill()
	var virus: VirusFront = _virus()
	for tick: int in range(1, ticks):
		virus.step(tick, _front)
	return virus


func test_the_needle_warns_and_then_the_virus_runs_and_dies_out() -> void:
	var virus: VirusFront = _outbreak(35)
	assert_int(virus.mark_tick).is_greater(0)
	assert_float(virus.mark_progress(35)).is_between(0.05, 0.3)
	assert_bool(virus.is_running()).is_false()
	virus.powered = false
	virus.mark_tick = 36
	virus.step(36, _front)
	assert_bool(virus.is_running()).is_false()
	virus.powered = true
	virus.mark_tick = 37
	virus.step(37, _front)
	assert_bool(virus.is_running()).is_true()
	assert_int(virus.outbreaks).is_equal(1)
	virus.powered = false
	var full: int = _grid.mycelium_cells
	for tick: int in range(38, 600):
		virus.step(tick, _front)
	assert_bool(virus.is_running()).is_false()
	assert_int(_grid.mycelium_cells).is_between(int(full * 0.5), full - 300)


func test_a_scab_stops_the_virus_and_opens_again() -> void:
	_spec.virus_period = 1000
	_spec.virus_reach = 60
	_params.scab_ticks = 400
	_fill()
	var virus: VirusFront = _virus()
	var ditch: PackedInt32Array = PackedInt32Array()
	for y: int in DishGrid.SIZE:
		for x: int in range(92, 95):
			var cell: int = y * DishGrid.SIZE + x
			if _grid.kind[cell] == DishGrid.MYCELIUM:
				_grid.clear(cell)
				ditch.append(cell)
	virus.seal(ditch, 0)
	assert_int(_grid.kind[ditch[0]]).is_equal(DishGrid.SCAB)
	virus.mark_at = Vector2(60.0, C)
	virus.mark_tick = 1
	for tick: int in range(1, 390):
		virus.step(tick, _front)
	assert_int(_grid.count_kind_in_circle(60.0, C, 10.0, DishGrid.MYCELIUM)).is_less(20)
	assert_int(_grid.count_kind_in_circle(130.0, C, 10.0, DishGrid.EMPTY)).is_equal(0)
	virus.step(401, _front)
	assert_int(_grid.kind[ditch[0]]).is_equal(DishGrid.EMPTY)


func test_a_burst_burns_the_sickness_out_and_memory_makes_immune() -> void:
	_params.rule_memory = true
	_params.rule_apoptosis = true
	_spec.virus_period = 1000
	_spec.virus_reach = 6
	_fill()
	var virus: VirusFront = _virus()
	virus.mark_at = Vector2(C, C)
	virus.mark_tick = 1
	virus.step(1, _front)
	var sick: int = virus.sick_cells
	assert_int(sick).is_greater(10)
	assert_bool(virus.is_sick(DishGrid.index_of(C, C))).is_true()
	assert_int(virus.burn_out(C, C, 6.0)).is_equal(sick)
	assert_bool(virus.is_running()).is_false()
	virus.mark_tick = 2
	var back: float = 0.0
	for tick: int in range(2, 200):
		virus.step(tick, _front)
		back += virus.energy
	assert_float(back).is_greater(0.0)
	var hole: int = DishGrid.index_of(C, C)
	_grid.set_mycelium(hole, 200, 0)
	virus.mark_tick = 200
	virus.step(200, _front)
	assert_bool(virus.is_sick(hole)).is_false()
	virus.forget(hole)


func test_growth_over_a_socket_cuts_the_line_of_its_machine() -> void:
	_spec.power_lines = 3
	var lines: PowerLines = PowerLines.new(_grid, _spec, _params, SimRng.new(4), _events)
	assert_int(lines.count()).is_equal(3)
	var at: Vector2 = lines.socket(PowerLines.Machine.COOLING)
	for cell: int in _grid.cells_in_circle(at.x, at.y, PowerLines.RADIUS):
		_grid.set_mycelium(cell, 0, 0)
	var cut: int = -1
	for tick: int in 120:
		cut = maxi(cut, lines.step(tick))
	assert_int(cut).is_equal(PowerLines.Machine.COOLING)
	assert_bool(lines.is_cut(PowerLines.Machine.COOLING)).is_true()
	assert_bool(lines.is_cut(PowerLines.Machine.LAMP)).is_false()
	assert_int(lines.lines_left).is_equal(2)


func test_a_dead_machine_stops_its_hazard_and_pays() -> void:
	var levels: Dictionary[String, int] = {"adrenaline": 1, "legion": 1}
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_LAB, 2), MutationRules.params(levels), SimRng.new(5)
	)
	sim.drop_spore(C, C)
	var hazards: DishHazards = sim.hazards
	assert_bool(hazards.chamber.is_active()).is_true()
	assert_bool(hazards.frost.is_cold()).is_true()
	for cell: int in DishGrid.CELLS:
		sim.grid.set_mycelium(cell, 0, 0)
	var ticks_left: int = sim.ticks_left
	var before: float = sim.biomass
	for tick: int in 120:
		for line: int in hazards.lines.count():
			hazards.lines.eaten[line] = maxf(hazards.lines.eaten[line], 0.99)
		hazards.step(sim)
		sim.ticks += 1
	assert_float(hazards.chamber.width).is_equal(0.0)
	assert_bool(hazards.frost.powered).is_false()
	assert_bool(hazards.virus.powered).is_false()
	assert_int(sim.ticks_left).is_greater(ticks_left)
	assert_float(sim.biomass).is_greater_equal(before + 3.0 * PowerLines.LINE_FOOD)
	assert_int(sim.spores.count).is_greater(0)


func test_the_mat_spreads_from_its_front() -> void:
	var sim: DishSim = DishSim.new(DishDefs.spec(0, 0), RunParams.new(), SimRng.new(5))
	sim.drop_spore(C, C)
	var mat: MatSpread = sim.mat
	assert_int(mat.front.count).is_greater(0)
	var before: int = sim.grid.mycelium_cells
	for tick: int in 60:
		mat.step(sim, SimRng.new(tick))
	assert_int(sim.grid.mycelium_cells).is_greater(before)


func test_the_bot_answers_a_swimmer_and_a_needle() -> void:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_REACTOR, 0), RunParams.new(), SimRng.new(5)
	)
	sim.drop_spore(C, C)
	assert_bool(BotReflexes.slash_swimmer(sim)).is_false()
	for cell: int in sim.grid.cells_in_circle(C, C, 20.0):
		sim.grid.set_mycelium(cell, 0, 0)
	sim.hazards.stream.swimmer_back[0] = 0
	sim.hazards.stream.swimmer_x[0] = C
	sim.hazards.stream.swimmer_y[0] = C
	assert_bool(BotReflexes.slash_swimmer(sim)).is_true()
	assert_int(sim.hazards.stream.kills).is_equal(1)
	assert_vector(BotReflexes.urgent_burst(sim)).is_equal(Vector2.ZERO)
	assert_float(BotReflexes.cold_detour(sim, Vector2(C, C))).is_equal(1.0)


func test_every_dish_plays_the_same_twice() -> void:
	for dish: int in DishDefs.DISH_COUNT:
		var marks: Array[int] = []
		for attempt: int in 2:
			var sim: DishSim = DishSim.new(
				DishDefs.spec(dish, DishDefs.MAX_TIER), RunParams.new(), SimRng.new(77)
			)
			var bot: BotPlayer = BotPlayer.new(SimRng.new(78))
			while sim.phase != DishSim.Phase.ENDED and sim.ticks < 500:
				bot.act(sim)
				sim.step()
				sim.events.clear()
			marks.append(hash([sim.grid.kind, sim.biomass, sim.tip_count]))
		assert_int(marks[0]).override_failure_message("dish %d" % dish).is_equal(marks[1])
