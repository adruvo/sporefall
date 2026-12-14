extends GdUnitTestSuite
## What a cut is worth, the vein tree, the overgrowth of the finale and the food finder.

const C: float = DishGrid.CENTER


func _colony(tick: int = 0) -> DishGrid:
	var grid: DishGrid = DishGrid.new()
	for cell: int in grid.cells_in_circle(C, C, 30.0):
		grid.set_mycelium(cell, 0, tick)
	return grid


func test_young_growth_holds_no_sap_and_veins_hold_double() -> void:
	var grid: DishGrid = _colony()
	var pruner: Pruner = Pruner.new(grid, 1.0)
	var cell: int = DishGrid.index_of(C, C)
	assert_int(pruner.sap_of(cell, Pruner.RIPE_TICKS - 1)).is_equal(0)
	assert_int(pruner.sap_of(cell, Pruner.RIPE_TICKS)).is_equal(1)
	grid.lay_vein(cell, -1, 0, Pruner.VEIN_FLOW)
	assert_int(pruner.sap_of(cell, Pruner.RIPE_TICKS)).is_equal(2)
	assert_int(pruner.sap_of(0, 9999)).is_equal(0)


func test_a_stroke_frees_sap_once_and_starts_a_surge() -> void:
	var grid: DishGrid = _colony()
	var pruner: Pruner = Pruner.new(grid, 1.0)
	var from: Vector2 = Vector2(C - 8.0, C)
	var to: Vector2 = Vector2(C + 8.0, C)
	var worth: int = pruner.worth(from, to, 200)
	assert_int(worth).is_greater(20)
	var cells: PackedInt32Array = pruner.cells_under(from, to)
	var shoots: int = pruner.bleed(cells, 200)
	@warning_ignore("integer_division")
	assert_int(shoots).is_equal(worth / Pruner.SAP_PER_SHOOT)
	assert_int(pruner.total_sap).is_equal(worth)
	assert_bool(pruner.is_surging()).is_true()
	for cell: int in cells:
		grid.clear(cell)
	assert_int(pruner.worth(from, to, 200)).is_equal(0)
	for tick: int in int(Pruner.MAX_SURGE) + 1:
		pruner.step()
	assert_bool(pruner.is_surging()).is_false()


func test_a_second_cut_during_a_surge_frees_nothing() -> void:
	var pruner: Pruner = Pruner.new(_colony(), 1.0)
	var first: PackedInt32Array = pruner.cells_under(Vector2(C - 8.0, C), Vector2(C, C))
	var rest: PackedInt32Array = pruner.cells_under(Vector2(C, C + 3.0), Vector2(C + 8.0, C + 3.0))
	assert_int(pruner.bleed(first, 200)).is_greater(0)
	# The pieces of one swipe count together, a new one has to wait for the surge to end.
	assert_int(pruner.bleed(rest, 203)).is_greater(0)
	assert_bool(pruner.is_ready(203 + Pruner.STROKE_TICKS)).is_false()
	var before: float = pruner.surge
	assert_int(pruner.bleed(rest, 203 + Pruner.STROKE_TICKS)).is_equal(0)
	# It even costs a part of the surge.
	assert_float(pruner.surge).is_less(before)
	pruner.surge = 0.0
	assert_int(pruner.bleed(rest, 400)).is_greater(0)


func test_the_surge_has_a_cap_that_clean_cut_raises() -> void:
	var caps: Array[float] = []
	for feed: float in [1.0, 2.0]:
		var pruner: Pruner = Pruner.new(_colony(), feed)
		pruner.bleed(pruner.cells_under(Vector2(C - 28.0, C), Vector2(C + 28.0, C)), 500)
		caps.append(pruner.surge)
	assert_float(caps[0]).is_equal(Pruner.MAX_SURGE)
	assert_float(caps[1]).is_equal(Pruner.MAX_SURGE * 2.0)


func test_find_edge_gives_a_living_cell_next_to_bare_agar() -> void:
	var grid: DishGrid = _colony()
	var pruner: Pruner = Pruner.new(grid, 1.0)
	var front: CellQueue = CellQueue.new(DishGrid.CELLS)
	assert_int(pruner.find_edge(front).x).is_equal(-1)
	front.push(DishGrid.index_of(C, C))
	for cell: int in grid.cells_in_circle(C + 29.0, C, 2.0):
		front.push(cell)
	var edge: Vector2i = pruner.find_edge(front)
	assert_int(grid.kind[edge.x]).is_equal(DishGrid.MYCELIUM)
	assert_int(grid.kind[edge.y]).is_equal(DishGrid.EMPTY)


## Cells covered after a run on the first dish with nothing but the shears in use.
func _covered(seed_value: int, prunes: bool) -> int:
	var params: RunParams = RunParams.new()
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_AGAR, 1), params, SimRng.new(seed_value)
	)
	sim.drop_spore(C, C)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(seed_value))
	for tick: int in 900:
		sim.step()
		if prunes and tick % BotPlayer.PRUNE_TICKS == 0:
			var cut: PackedVector2Array = bot.find_cut(sim)
			if cut.size() == 2:
				sim.prune(cut[0], cut[1])
	return sim.grid.mycelium_cells


func test_pruning_alone_makes_colonies_cover_more() -> void:
	var left_alone: int = 0
	var pruned: int = 0
	for seed_value: int in 8:
		left_alone += _covered(seed_value + 50, false)
		pruned += _covered(seed_value + 50, true)
	print("cover left alone %d, pruned %d" % [left_alone, pruned])
	assert_int(pruned).is_greater(int(float(left_alone) * 1.1))


func test_vein_tree_loads_add_up_at_the_origin() -> void:
	var grid: DishGrid = _colony()
	var tree: VeinTree = VeinTree.new(grid)
	var origin: int = DishGrid.index_of(C + 10.0, C)
	tree.begin(origin, false)
	var rounds: int = 0
	while not tree.work(200):
		rounds += 1
	assert_int(rounds).is_greater(5)
	assert_int(tree.order.size()).is_equal(grid.mycelium_cells)
	assert_int(tree.carried[origin]).is_equal(grid.mycelium_cells - 1)
	# Every cell hangs on one that carries more than it does itself.
	var wrong: int = 0
	for cell: int in tree.order:
		if cell != origin and tree.carried[tree.parent[cell]] <= tree.carried[cell]:
			wrong += 1
	assert_int(wrong).is_equal(0)


func test_vein_tree_keeps_up_during_a_run() -> void:
	var grid: DishGrid = _colony()
	var tree: VeinTree = VeinTree.new(grid)
	for tick: int in VeinTree.ROUND_TICKS * 3:
		tree.step(Vector2(C, C))
	assert_int(grid.flow[DishGrid.index_of(C, C)]).is_greater(grid.mycelium_cells - 10)
	# The first spore was cut away: the tree starts from the closest cell that is left.
	tree = VeinTree.new(grid)
	for cell: int in grid.cells_in_circle(C, C, 4.0):
		grid.clear(cell)
	tree.step(Vector2(C, C))
	assert_int(tree.stage).is_equal(VeinTree.Stage.PATHS)
	var empty: VeinTree = VeinTree.new(DishGrid.new())
	empty.step(Vector2(C, C))
	assert_int(empty.stage).is_equal(VeinTree.Stage.IDLE)


func test_overgrowth_closes_the_whole_dish_in_the_given_time() -> void:
	var grid: DishGrid = _colony()
	for cell: int in grid.cells_in_circle(C + 50.0, C, 8.0):
		grid.set_rival(cell, 1)
	for cell: int in grid.cells_in_circle(C - 50.0, C, 8.0):
		grid.set_antibiotic(cell)
	var bare: int = grid.dish_cells - grid.mycelium_cells
	var growth: Overgrowth = Overgrowth.new(grid, Vector2(C, C), 900)
	var grown: int = 0
	for left: int in range(30, 0, -1):
		grown += growth.step(left)
	assert_bool(growth.is_done()).is_true()
	assert_int(growth.tick).is_equal(930)
	assert_int(grown).is_equal(bare)
	assert_float(grid.coverage()).is_equal(1.0)
	assert_int(grid.rival_cells).is_equal(0)


func test_chain_reaction_finds_food_but_never_a_bloom() -> void:
	var content: DishContent = DishContent.new()
	content.add_node(C, C, 3.0, 5.0)
	content.add_node(C + 10.0, C, 4.0, 55.0, true)
	content.add_node(C + 30.0, C, 3.0, 5.0)
	var food: ChainReaction = ChainReaction.new(content)
	var alive: PackedByteArray = PackedByteArray([0, 1, 1])
	assert_int(food.nearest_food(alive, C, C, 42.0)).is_equal(2)
	assert_int(food.nearest_food(alive, C, C, 20.0)).is_equal(-1)
	assert_float(food.bend(alive, C, C, 1.0)).is_equal(1.0)
	assert_float(food.bend(alive, C + 20.0, C, 1.0)).is_less(1.0)
	food.queue_from(0, alive, 10)
	food.queue_from(0, alive, 10)
	assert_int(food.pending()).is_equal(1)
	assert_int(food.take_due(10).size()).is_equal(0)
	assert_array(Array(food.take_due(10 + ChainReaction.DELAY))).is_equal([0, 2])
	assert_int(food.pending()).is_equal(0)
