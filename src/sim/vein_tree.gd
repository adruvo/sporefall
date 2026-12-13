class_name VeinTree
extends RefCounted
## Finds which cells carry the colony. From the first spore it lays the cheapest way to
## every cell over rough ground (DishGrid.step_cost) and adds up how much of the colony
## hangs on each cell. Trunks, branches and twigs fall out of that by themselves.
##
## During a run the work is cut into small portions per tick: lay the paths, sum the loads,
## hand the result to the grid outward from the origin, start again.

enum Stage { IDLE, PATHS, LOADS, READY }

const BUCKETS: int = 32
const UNKNOWN: int = 1 << 30
const MIN_CELLS_PER_TICK: int = 60
## Ticks one full round of path laying takes on a big colony.
const ROUND_TICKS: int = 45

## Cells in the order they were reached, the cell each hangs on, the way to the origin and
## the number of cells behind it.
var order: PackedInt32Array = PackedInt32Array()
var parent: PackedInt32Array = PackedInt32Array()
var reach: PackedInt32Array = PackedInt32Array()
var carried: PackedInt32Array = PackedInt32Array()
var stage: Stage = Stage.IDLE

var _grid: DishGrid
var _everything: bool = false
var _settled: PackedByteArray = PackedByteArray()
var _buckets: Array[PackedInt32Array] = []
var _distance: int = 0
var _at: int = 0
var _empty_rounds: int = 0
var _cursor: int = 0


func _init(grid: DishGrid) -> void:
	_grid = grid
	parent.resize(DishGrid.CELLS)
	reach.resize(DishGrid.CELLS)
	carried.resize(DishGrid.CELLS)
	_settled.resize(DishGrid.CELLS)


## Starts over from a cell. With everything the paths cross bare agar, discs and rivals
## too, otherwise they stay inside the mycelium.
func begin(origin: int, everything: bool) -> void:
	_everything = everything
	order.clear()
	parent.fill(-1)
	reach.fill(UNKNOWN)
	carried.fill(0)
	_settled.fill(0)
	_buckets.clear()
	for index: int in BUCKETS:
		_buckets.append(PackedInt32Array())
	reach[origin] = 0
	_buckets[0].append(origin)
	_distance = 0
	_at = 0
	_empty_rounds = 0
	stage = Stage.PATHS


## Does about budget cells of work. True once the tree is complete.
func work(budget: int) -> bool:
	if stage == Stage.PATHS:
		_lay_paths(budget)
	elif stage == Stage.LOADS:
		_sum_loads(budget * 4)
	return stage == Stage.READY


## One tick of upkeep during a run.
func step(origin: Vector2) -> void:
	@warning_ignore("integer_division")
	var budget: int = maxi(_grid.mycelium_cells / ROUND_TICKS, MIN_CELLS_PER_TICK)
	if stage == Stage.IDLE:
		var root: int = _root_near(origin)
		if root >= 0:
			begin(root, false)
	elif stage == Stage.READY:
		_hand_over(budget * 3)
	else:
		work(budget)


## Writes finished cells into the grid, from the origin outward.
func _hand_over(budget: int) -> void:
	var until: int = mini(_cursor + budget, order.size())
	for index: int in range(_cursor, until):
		var cell: int = order[index]
		if _grid.kind[cell] == DishGrid.MYCELIUM:
			_grid.lay_vein(cell, parent[cell], reach[cell], carried[cell])
	_cursor = until
	if _cursor >= order.size():
		stage = Stage.IDLE


## The mycelium cell closest to where the first spore landed, it may have been cut away.
func _root_near(origin: Vector2) -> int:
	var middle: int = DishGrid.index_of(origin.x, origin.y)
	if _grid.kind[middle] == DishGrid.MYCELIUM:
		return middle
	for radius: int in [3, 8, 20, 60]:
		for cell: int in _grid.cells_in_circle(origin.x, origin.y, float(radius)):
			if _grid.kind[cell] == DishGrid.MYCELIUM:
				return cell
	return -1


## Dijkstra with a ring of buckets: steps are small whole numbers, so no heap is needed.
func _lay_paths(budget: int) -> void:
	var left: int = budget
	var kind: PackedByteArray = _grid.kind
	while left > 0 and _empty_rounds < BUCKETS:
		var slot: int = _distance % BUCKETS
		var bucket: PackedInt32Array = _buckets[slot]
		if _at >= bucket.size():
			_empty_rounds = _empty_rounds + 1 if bucket.is_empty() else 0
			_buckets[slot] = PackedInt32Array()
			_distance += 1
			_at = 0
			continue
		var cell: int = bucket[_at]
		_at += 1
		if _settled[cell] != 0:
			continue
		_settled[cell] = 1
		order.append(cell)
		left -= 1
		for side: int in 8:
			var next: int = cell + DishGrid.NEIGHBORS[side]
			if _settled[next] != 0:
				continue
			var next_kind: int = kind[next]
			if next_kind != DishGrid.MYCELIUM and (not _everything or next_kind == DishGrid.WALL):
				continue
			var way: int = _distance + _grid.step_cost(next, side)
			if way < reach[next]:
				reach[next] = way
				parent[next] = cell
				_buckets[way % BUCKETS].append(next)
	if _empty_rounds >= BUCKETS:
		_cursor = order.size() - 1
		stage = Stage.LOADS


## Every cell hands its load to the cell it hangs on, from the rim back to the origin.
func _sum_loads(budget: int) -> void:
	var until: int = maxi(_cursor - budget, 0)
	for index: int in range(_cursor, until, -1):
		var cell: int = order[index]
		carried[parent[cell]] += carried[cell] + 1
	_cursor = until
	if _cursor <= 0:
		_cursor = 0
		stage = Stage.READY
