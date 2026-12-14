class_name Overgrowth
extends RefCounted
## After the dish is consumed the colony closes over what is left: bare agar, discs and
## rivals alike. One vein tree is laid over the whole dish from the spot where the first
## spore landed, then revealed outward from there. It runs behind the takeover animation
## and pays nothing.

## The tree is planned in slices: all at once it costs several frames in the very moment the
## dish falls.
const CELLS_PER_STEP: int = 2500

## Goes on from the last tick of the run, so the view can keep the growth aging.
var tick: int = 0

var _grid: DishGrid
var _tree: VeinTree
var _shown: int = 0
var _planned: bool = false


func _init(grid: DishGrid, origin: Vector2, start_tick: int) -> void:
	_grid = grid
	tick = start_tick
	_tree = VeinTree.new(grid)
	_tree.begin(DishGrid.index_of(origin.x, origin.y), true)


func is_done() -> bool:
	return _planned and _shown >= _tree.order.size()


## Reveals more of the tree so that it is complete ticks_left steps from now. Returns the
## number of cells that were not mycelium before.
func step(ticks_left: int) -> int:
	tick += 1
	while not _planned:
		_planned = _tree.work(CELLS_PER_STEP)
		if not _planned and ticks_left > 1:
			return 0
	var left: int = _tree.order.size() - _shown
	var budget: int = ceili(float(left) / float(maxi(ticks_left, 1)))
	var grown: int = 0
	for index: int in mini(budget, left):
		var cell: int = _tree.order[_shown]
		_shown += 1
		if _grid.kind[cell] != DishGrid.MYCELIUM:
			_grid.set_mycelium(cell, 0, tick)
			grown += 1
		_grid.lay_vein(cell, _tree.parent[cell], _tree.reach[cell], _tree.carried[cell])
	return grown
