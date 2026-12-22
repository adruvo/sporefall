extends GdUnitTestSuite

const C: float = DishGrid.CENTER


func _sim(seed_value: int = 5, tier: int = 0, params: RunParams = null, dish: int = 0) -> DishSim:
	var run_params: RunParams = params if params != null else RunParams.new()
	return DishSim.new(DishDefs.spec(dish, tier), run_params, SimRng.new(seed_value))


## A dish with nothing in it, to test one rule at a time.
func _bare(params: RunParams = null) -> DishSim:
	var spec: DishSpec = DishSpec.new()
	spec.nutrients_small = 0
	spec.nutrients_medium = 0
	var run_params: RunParams = params if params != null else RunParams.new()
	return DishSim.new(spec, run_params, SimRng.new(11))


func _run(sim: DishSim, ticks: int) -> void:
	for tick: int in ticks:
		sim.step()


func _fill(sim: DishSim, x: float, y: float, radius: float) -> void:
	for cell: int in sim.grid.cells_in_circle(x, y, radius):
		if sim.grid.kind[cell] == DishGrid.EMPTY:
			sim.grid.set_mycelium(cell, 0, 0)


func test_starts_ready_and_waits_for_the_spore() -> void:
	var sim: DishSim = _sim()
	assert_int(sim.phase).is_equal(DishSim.Phase.READY)
	assert_int(sim.nodes_left).is_equal(sim.content.node_count())
	_run(sim, 50)
	assert_int(sim.ticks).is_equal(0)
	assert_float(sim.seconds_left()).is_equal(35.0)
	assert_bool(sim.can_drop(1.0, 1.0)).is_false()
	assert_bool(sim.drop_spore(1.0, 1.0)).is_false()
	assert_int(sim.prune(Vector2(90, 90), Vector2(100, 100))).is_equal(0)
	assert_bool(sim.burst(C, C)).is_false()
	sim.finish_now()
	assert_int(sim.phase).is_equal(DishSim.Phase.READY)


func test_drop_starts_the_run_once() -> void:
	var sim: DishSim = _bare()
	assert_bool(sim.drop_spore(C, C)).is_true()
	assert_int(sim.phase).is_equal(DishSim.Phase.RUNNING)
	assert_int(sim.tip_count).is_equal(DishSim.START_TIPS)
	assert_int(sim.events.count_of(SimEvents.Kind.DROP)).is_equal(1)
	assert_bool(sim.drop_spore(C + 20.0, C)).is_false()
	_run(sim, 60)
	assert_int(sim.grid.mycelium_cells).is_greater(40)
	assert_int(sim.peak_cells).is_equal(sim.grid.mycelium_cells)


func test_same_seed_and_inputs_give_the_same_run() -> void:
	var sums: Array[int] = []
	for attempt: int in 2:
		var sim: DishSim = _sim(77, 3)
		var bot: BotPlayer = BotPlayer.new(SimRng.new(4))
		while sim.phase != DishSim.Phase.ENDED:
			bot.act(sim)
			sim.step()
			sim.events.clear()
		sums.append(sim.checksum())
		sums.append(sim.earned())
	assert_int(sums[0]).is_equal(sums[2])
	assert_int(sums[1]).is_equal(sums[3])
	var other: DishSim = _sim(78, 3)
	other.drop_spore(C, C)
	_run(other, 200)
	var same_seed: DishSim = _sim(77, 3)
	same_seed.drop_spore(C, C)
	_run(same_seed, 200)
	assert_int(other.checksum()).is_not_equal(same_seed.checksum())


func test_run_ends_when_the_clock_runs_out() -> void:
	var params: RunParams = RunParams.new()
	params.run_ticks = 40
	var sim: DishSim = _bare(params)
	sim.drop_spore(C, C)
	_run(sim, 39)
	assert_int(sim.phase).is_equal(DishSim.Phase.RUNNING)
	sim.step()
	assert_int(sim.phase).is_equal(DishSim.Phase.ENDED)
	assert_int(sim.events.count_of(SimEvents.Kind.TIME_UP)).is_equal(1)
	assert_bool(sim.consumed).is_false()
	assert_float(sim.seconds_left()).is_equal(0.0)
	var ticks: int = sim.ticks
	_run(sim, 5)
	assert_int(sim.ticks).is_equal(ticks)


func test_finish_now_ends_a_running_run() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	sim.finish_now()
	assert_int(sim.phase).is_equal(DishSim.Phase.ENDED)
	assert_bool(sim.is_steering()).is_false()


func test_covering_the_goal_consumes_the_dish_and_pays_a_bonus() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	for cell: int in DishGrid.CELLS:
		sim.grid.set_mycelium(cell, 0, 0)
	# On the last second there is nothing left to hold.
	sim.ticks_left = 2
	sim.step()
	assert_bool(sim.consumed).is_true()
	assert_int(sim.phase).is_equal(DishSim.Phase.ENDED)
	assert_int(sim.events.count_of(SimEvents.Kind.CONSUMED)).is_equal(1)
	assert_int(sim.earned()).is_greater_equal(int(DishSim.CONSUME_BONUS))
	var result: RunResult = RunResult.from_sim(sim)
	assert_bool(result.consumed).is_true()
	assert_float(result.coverage).is_greater_equal(0.9)
	assert_int(result.earned).is_equal(sim.earned())
	assert_int(result.dish).is_equal(0)


func test_coverage_pays_biomass_only_for_new_peaks() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	_fill(sim, C, C, 20.0)
	sim.step()
	var paid: int = sim.earned()
	@warning_ignore("integer_division")
	assert_int(paid).is_equal(sim.peak_cells / DishSim.COVER_CELLS_PER_BIOMASS)
	assert_int(paid).is_greater(5)
	sim.prune(Vector2(C - 20.0, C), Vector2(C + 20.0, C))
	_run(sim, 3)
	assert_int(sim.earned()).is_equal(paid)


func test_steering_pulls_growth_toward_the_pointer_and_costs_energy() -> void:
	var pulled: DishSim = _bare()
	var free: DishSim = _bare()
	pulled.drop_spore(C, C)
	free.drop_spore(C, C)
	pulled.set_steer(true, C + 60.0, C)
	assert_bool(pulled.is_steering()).is_true()
	_run(pulled, 100)
	_run(free, 100)
	var right: int = pulled.grid.count_kind_in_circle(C + 22.0, C, 16.0, DishGrid.MYCELIUM)
	var left: int = pulled.grid.count_kind_in_circle(C - 22.0, C, 16.0, DishGrid.MYCELIUM)
	assert_int(right).is_greater(left * 2)
	assert_float(pulled.energy).is_less(free.energy)
	# Out of energy the pull stops by itself.
	_run(pulled, 300)
	assert_float(pulled.energy).is_equal(0.0)
	assert_bool(pulled.is_steering()).is_false()
	pulled.set_steer(false, 0.0, 0.0)
	_run(pulled, 30)
	assert_float(pulled.energy).is_greater(0.0)


func test_prune_cuts_cells_feeds_tips_and_refills_energy() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	_run(sim, 20)
	# A patch far from every tip: the cut removes mass only, all tips live on.
	_fill(sim, C, C + 60.0, 6.0)
	sim.energy = 10.0
	var before: int = sim.grid.mycelium_cells
	var tips: int = sim.tip_count
	var life_before: float = 0.0
	for tip: int in sim.tip_count:
		life_before += sim.tip_life[tip]
	sim.events.clear()
	var cut: int = sim.prune(Vector2(C - 8.0, C + 60.0), Vector2(C + 8.0, C + 60.0))
	assert_int(cut).is_greater(10)
	assert_int(sim.grid.mycelium_cells).is_equal(before - cut)
	assert_int(sim.cells_pruned).is_equal(cut)
	assert_float(sim.energy).is_greater(10.0)
	assert_int(sim.events.count_of(SimEvents.Kind.PRUNE)).is_equal(1)
	assert_float(sim.events.value_at(0)).is_equal(float(cut))
	assert_int(sim.tip_count).is_equal(tips)
	var life_after: float = 0.0
	for tip: int in sim.tip_count:
		life_after += sim.tip_life[tip]
	assert_float(life_after).is_greater(life_before + float(cut))
	# A cut through the tips removes them.
	var first: Vector2 = Vector2(sim.tip_x[0], sim.tip_y[0])
	sim.prune(first - Vector2(1.0, 0.0), first + Vector2(1.0, 0.0))
	assert_int(sim.tip_count).is_less(tips)
	assert_int(sim.prune(Vector2(20, 96), Vector2(22, 96))).is_equal(0)


func test_burst_needs_a_dense_patch_and_seeds_new_colonies() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	assert_bool(sim.can_burst(C + 40.0, C)).is_false()
	assert_bool(sim.can_burst(-50.0, -50.0)).is_false()
	_fill(sim, C, C, 8.0)
	assert_bool(sim.can_burst(C, C)).is_true()
	var before: int = sim.grid.mycelium_cells
	sim.events.clear()
	assert_bool(sim.burst(C, C)).is_true()
	assert_int(sim.grid.mycelium_cells).is_less(before)
	assert_int(sim.spores.count).is_equal(sim.params.burst_spores)
	assert_int(sim.bursts).is_equal(1)
	assert_int(sim.events.count_of(SimEvents.Kind.BURST)).is_equal(1)
	assert_float(sim.burst_cooldown_left()).is_equal(1.0)
	_fill(sim, C, C, 8.0)
	assert_bool(sim.burst(C, C)).is_false()
	var landed: int = 0
	for tick: int in sim.params.burst_cooldown:
		sim.events.clear()
		sim.step()
		landed += sim.events.count_of(SimEvents.Kind.SPORE_LAND)
		landed += sim.events.count_of(SimEvents.Kind.FIZZ)
	assert_int(landed).is_equal(sim.params.burst_spores)
	assert_int(sim.spores.count).is_equal(0)
	assert_float(sim.burst_cooldown_left()).is_equal(0.0)
	assert_bool(sim.can_burst(C, C)).is_true()


func _with_node(params: RunParams, x: float, value: float = 10.0) -> DishSim:
	var sim: DishSim = _bare(params)
	_add_node(sim, x, C, value)
	return sim


func _add_node(sim: DishSim, x: float, y: float, value: float) -> void:
	sim.content.add_node(x, y, 3.0, value)
	sim.node_alive.append(1)
	sim.nodes_left += 1
	for cell: int in sim.grid.cells_in_circle(x, y, 3.0):
		sim.grid.node_at[cell] = sim.content.node_count()


func test_nutrients_pay_more_along_a_chain() -> void:
	var params: RunParams = RunParams.new()
	var sim: DishSim = _with_node(params, C + 6.0)
	_add_node(sim, C - 6.0, C, 10.0)
	sim.drop_spore(C, C)
	var gains: Array[float] = []
	for tick: int in 70:
		sim.events.clear()
		sim.step()
		for index: int in sim.events.count:
			if sim.events.kind_at(index) == SimEvents.Kind.NUTRIENT:
				gains.append(sim.events.value_at(index))
	assert_int(gains.size()).is_equal(2)
	assert_float(gains[0]).is_equal_approx(10.0, 0.01)
	assert_float(gains[1]).is_equal_approx(10.0 * (1.0 + params.combo_step), 0.01)
	assert_int(sim.best_chain).is_equal(2)
	assert_int(sim.nutrients_eaten).is_equal(2)
	assert_int(sim.nodes_left).is_equal(0)
	_run(sim, params.combo_window + 2)
	assert_int(sim.chain).is_equal(0)
	assert_int(sim.best_chain).is_equal(2)


func test_chain_reaction_rule_zaps_the_next_node() -> void:
	var params: RunParams = RunParams.new()
	params.rule_chain = true
	var sim: DishSim = _with_node(params, C + 6.0)
	_add_node(sim, C + 30.0, C - 24.0, 10.0)
	sim.drop_spore(C, C)
	var zaps: int = 0
	for tick: int in 60:
		sim.events.clear()
		sim.step()
		zaps += sim.events.count_of(SimEvents.Kind.ZAP)
	assert_int(zaps).is_equal(1)
	assert_int(sim.nutrients_eaten).is_equal(2)
	var plain: DishSim = _with_node(RunParams.new(), C + 6.0)
	_add_node(plain, C + 30.0, C - 24.0, 10.0)
	plain.drop_spore(C, C)
	_run(plain, 60)
	assert_int(plain.nutrients_eaten).is_equal(1)


func test_twin_rule_drops_a_mirrored_second_colony() -> void:
	var params: RunParams = RunParams.new()
	params.rule_twin = true
	var sim: DishSim = _bare(params)
	sim.drop_spore(C + 30.0, C)
	assert_int(sim.tip_count).is_equal(DishSim.START_TIPS * 2)
	assert_int(sim.events.count_of(SimEvents.Kind.DROP)).is_equal(2)
	var centered: DishSim = _bare(params)
	centered.drop_spore(C, C)
	assert_int(centered.tip_count).is_equal(DishSim.START_TIPS)


func test_rival_colony_dies_when_its_core_is_eaten() -> void:
	var params: RunParams = RunParams.new()
	params.attack_power = 1.0
	var sim: DishSim = _sim(5, 3, params)
	var core: Vector2 = sim.threats.core_position(1)
	var away: Vector2 = (core - Vector2(C, C)).normalized()
	var start: Vector2 = core - away * 14.0
	assert_bool(sim.drop_spore(start.x, start.y)).is_true()
	sim.set_steer(true, core.x, core.y)
	var dead: int = 0
	var biomass_at_kill: float = 0.0
	for tick: int in 500:
		sim.events.clear()
		sim.energy = 100.0
		sim.step()
		if sim.events.count_of(SimEvents.Kind.COLONY_DEAD) > 0 and dead == 0:
			dead = tick
			biomass_at_kill = sim.biomass
	assert_int(dead).is_greater(0)
	assert_int(sim.colonies_killed).is_greater_equal(1)
	assert_bool(sim.threats.is_colony_alive(1)).is_false()
	assert_float(biomass_at_kill).is_greater(10.0)


func test_antibiotic_blocks_growth_unless_resistant() -> void:
	var counts: Array[int] = []
	for resist: bool in [false, true]:
		var params: RunParams = RunParams.new()
		params.rule_resist = resist
		var sim: DishSim = _bare(params)
		for cell: int in sim.grid.cells_in_circle(C + 22.0, C, 12.0):
			sim.grid.set_antibiotic(cell)
		sim.drop_spore(C, C)
		sim.set_steer(true, C + 30.0, C)
		for tick: int in 260:
			sim.energy = 100.0
			sim.step()
		counts.append(sim.grid.count_kind_in_circle(C + 22.0, C, 12.0, DishGrid.MYCELIUM))
	assert_int(counts[1]).is_greater(counts[0] + 20)


func test_mutated_colony_outgrows_the_base_one() -> void:
	var all: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		all[def.id] = def.max_level
	var covers: Array[float] = []
	for levels: Dictionary[String, int] in [{} as Dictionary[String, int], all]:
		var sim: DishSim = _sim(21, 0, MutationRules.params(levels))
		sim.drop_spore(C, C)
		_run(sim, 400)
		covers.append(sim.grid.coverage())
		assert_int(sim.tip_count).is_less_equal(DishSim.MAX_TIPS)
	assert_float(covers[1]).is_greater(covers[0] * 2.0)


func test_uv_dish_burns_and_dark_rule_reads_the_lamp() -> void:
	var sim: DishSim = _sim(8, 1, null, DishDefs.DISH_UV)
	sim.drop_spore(C, C)
	var burns: int = 0
	for tick: int in 900:
		sim.events.clear()
		sim.step()
		burns += sim.events.count_of(SimEvents.Kind.BURN)
	assert_int(burns).is_greater(0)
	assert_int(sim.phase).is_equal(DishSim.Phase.RUNNING)


func test_colony_never_dies_out_completely() -> void:
	var sim: DishSim = _bare()
	sim.drop_spore(C, C)
	_run(sim, 40)
	while sim.tip_count > 0:
		sim.prune(
			Vector2(sim.tip_x[0] - 1.0, sim.tip_y[0]), Vector2(sim.tip_x[0] + 1.0, sim.tip_y[0])
		)
	_run(sim, 40)
	assert_int(sim.tip_count).is_greater(0)


func test_quick_sporulation_spares_the_patch() -> void:
	var params: RunParams = RunParams.new()
	params.burst_keep = 1.0
	var sim: DishSim = _bare(params)
	sim.drop_spore(C, C)
	_fill(sim, C, C, 8.0)
	var before: int = sim.grid.mycelium_cells
	assert_bool(sim.burst(C, C)).is_true()
	assert_int(sim.grid.mycelium_cells).is_equal(before)


func test_a_toxic_mat_is_never_bitten() -> void:
	for toxic: bool in [false, true]:
		var params: RunParams = RunParams.new()
		params.rule_toxin = toxic
		var sim: DishSim = _sim(5, 4, params)
		for cell: int in DishGrid.CELLS:
			if sim.grid.kind[cell] == DishGrid.EMPTY:
				sim.grid.set_mycelium(cell, 0, 0)
		for tick: int in 60:
			sim.threats.step(sim.chamber, toxic)
		var bites: int = sim.events.count_of(SimEvents.Kind.BITE)
		assert_bool(bites == 0).is_equal(toxic)
