extends GdUnitTestSuite


func test_new_grid_is_a_round_dish_inside_a_wall() -> void:
	var grid: DishGrid = DishGrid.new()
	assert_int(grid.kind[0]).is_equal(DishGrid.WALL)
	assert_int(grid.kind[DishGrid.index_of(DishGrid.CENTER, DishGrid.CENTER)]).is_equal(
		DishGrid.EMPTY
	)
	var area: float = PI * DishGrid.RADIUS * DishGrid.RADIUS
	assert_float(float(grid.dish_cells)).is_between(area * 0.98, area * 1.02)
	assert_float(grid.coverage()).is_equal(0.0)
	# Every dish cell keeps all eight neighbors inside the buffer.
	for index: int in DishGrid.CELLS:
		if grid.kind[index] == DishGrid.WALL:
			continue
		for offset: int in DishGrid.NEIGHBORS:
			assert_bool(index + offset >= 0 and index + offset < DishGrid.CELLS).is_true()


func test_index_helpers() -> void:
	assert_int(DishGrid.index_of(3.7, 2.2)).is_equal(2 * DishGrid.SIZE + 3)
	assert_int(DishGrid.index_of(-5.0, 9999.0)).is_equal((DishGrid.SIZE - 1) * DishGrid.SIZE)
	assert_vector(DishGrid.cell_center(2 * DishGrid.SIZE + 3)).is_equal(Vector2(3.5, 2.5))
	assert_bool(DishGrid.inside_dish(DishGrid.CENTER, DishGrid.CENTER)).is_true()
	assert_bool(DishGrid.inside_dish(1.0, 1.0)).is_false()


func test_mycelium_counts_and_fills_both_buffers() -> void:
	var grid: DishGrid = DishGrid.new()
	var cell: int = DishGrid.index_of(100.0, 100.0)
	grid.dirty = false
	grid.set_mycelium(cell, 40, 60)
	assert_int(grid.kind[cell]).is_equal(DishGrid.MYCELIUM)
	assert_int(grid.mycelium_cells).is_equal(1)
	assert_int(grid.tex_a[cell * 4]).is_equal(255)
	assert_int(grid.tex_b[cell * 4]).is_equal(20)
	assert_int(grid.tex_b[cell * 4 + 1]).is_equal(10)
	assert_bool(grid.dirty).is_true()
	grid.set_mycelium(cell, 99, 0)
	assert_int(grid.mycelium_cells).is_equal(1)
	assert_int(grid.depth[cell]).is_equal(40)
	grid.set_mycelium(0, 1, 1)
	assert_int(grid.kind[0]).is_equal(DishGrid.WALL)
	grid.set_mycelium(cell + 1, 100000, 100000, true)
	assert_int(grid.tex_b[(cell + 1) * 4]).is_equal(255)
	assert_int(grid.tex_b[(cell + 1) * 4 + 1]).is_equal(255)
	assert_int(grid.tex_b[(cell + 1) * 4 + 2]).is_equal(255)


func test_rival_antibiotic_and_clear_keep_counts_right() -> void:
	var grid: DishGrid = DishGrid.new()
	var cell: int = DishGrid.index_of(90.0, 90.0)
	grid.set_mycelium(cell, 0, 0)
	grid.set_rival(cell, 2)
	assert_int(grid.mycelium_cells).is_equal(0)
	assert_int(grid.rival_cells).is_equal(1)
	assert_int(grid.colony[cell]).is_equal(2)
	grid.set_rival(cell, 3)
	assert_int(grid.colony[cell]).is_equal(2)
	grid.set_mycelium(cell, 0, 0)
	assert_int(grid.rival_cells).is_equal(0)
	assert_int(grid.colony[cell]).is_equal(0)
	grid.set_antibiotic(cell)
	assert_int(grid.kind[cell]).is_equal(DishGrid.MYCELIUM)
	grid.clear(cell)
	assert_int(grid.kind[cell]).is_equal(DishGrid.EMPTY)
	assert_int(grid.mycelium_cells).is_equal(0)
	grid.set_antibiotic(cell)
	assert_int(grid.kind[cell]).is_equal(DishGrid.ANTIBIOTIC)
	assert_int(grid.tex_a[cell * 4 + 2]).is_equal(255)
	grid.set_mycelium(cell, 0, 0)
	assert_int(grid.tex_a[cell * 4 + 2]).is_equal(0)
	grid.set_rival(cell + 1, 1)
	grid.clear(cell + 1)
	assert_int(grid.rival_cells).is_equal(0)
	grid.clear(0)
	assert_int(grid.kind[0]).is_equal(DishGrid.WALL)


func test_circles() -> void:
	var grid: DishGrid = DishGrid.new()
	var cells: PackedInt32Array = grid.cells_in_circle(96.0, 96.0, 5.0)
	assert_float(float(cells.size())).is_between(70.0, 88.0)
	assert_int(grid.cells_in_circle(0.0, 0.0, 3.0).size()).is_equal(0)
	for cell: int in cells:
		grid.set_mycelium(cell, 0, 0)
	assert_int(grid.count_kind_in_circle(96.0, 96.0, 5.0, DishGrid.MYCELIUM)).is_equal(cells.size())
	assert_int(grid.count_kind_in_circle(96.0, 96.0, 5.0, DishGrid.RIVAL)).is_equal(0)
	assert_float(grid.coverage()).is_greater(0.0)


func test_cell_queue_keeps_order_and_refuses_duplicates() -> void:
	var queue: CellQueue = CellQueue.new(8)
	assert_int(queue.pop()).is_equal(-1)
	assert_bool(queue.push(3)).is_true()
	assert_bool(queue.push(3)).is_false()
	assert_bool(queue.push(5)).is_true()
	assert_bool(queue.has(5)).is_true()
	assert_int(queue.count).is_equal(2)
	assert_int(queue.pop()).is_equal(3)
	assert_bool(queue.has(3)).is_false()
	# Wraps around the ring many times without losing anything.
	for round_index: int in 40:
		if not queue.has(round_index % 8):
			assert_bool(queue.push(round_index % 8)).is_true()
		queue.pop()
	assert_int(queue.count).is_less_equal(2)
