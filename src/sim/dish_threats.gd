class_name DishThreats
extends RefCounted
## Everything in the agar that works against the colony: rival bacteria that grow and bite
## back, and antibiotic discs. The light of the second dish is UvChamber.

const CORE_RADIUS: float = 1.7
const CORE_TOUGHNESS: float = 5.0
const CELL_TOUGHNESS: float = 1.0
const ANTIBIOTIC_TOUGHNESS: float = 2.0
## One rival colony never grows past this share of the dish.
const COLONY_CAP_SHARE: float = 0.07
## Chance that a light fed rival grows a cell while it sits in the dark.
const DARK_GROWTH: float = 0.35
## Biomass of one eaten cell. Discs feed only a colony that resists them.
const RIVAL_FOOD: float = 0.3
const DISC_FOOD: float = 0.3
## Tips that break out of a rival core that joined the colony.
const SYMBIONT_TIPS: int = 8

var colonies_alive: int = 0

var _grid: DishGrid
var _spec: DishSpec
var _rng: SimRng
var _events: SimEvents
var _front: CellQueue = CellQueue.new(DishGrid.CELLS)
var _core_x: PackedFloat32Array = PackedFloat32Array()
var _core_y: PackedFloat32Array = PackedFloat32Array()
var _alive: PackedByteArray = PackedByteArray()
var _cells: PackedInt32Array = PackedInt32Array()
var _growth_budget: float = 0.0


func _init(grid: DishGrid, spec: DishSpec, rng: SimRng, events: SimEvents) -> void:
	_grid = grid
	_spec = spec
	_rng = rng
	_events = events


## Stamps the antibiotic discs and the starting rival colonies into the grid.
func place(content: DishContent) -> void:
	for index: int in content.antibiotic_count():
		var cells: PackedInt32Array = _grid.cells_in_circle(
			content.antibiotic_x[index],
			content.antibiotic_y[index],
			content.antibiotic_radius[index]
		)
		for cell: int in cells:
			_grid.set_antibiotic(cell)
	for index: int in content.rival_count():
		var colony_id: int = index + 1
		_core_x.append(content.rival_x[index])
		_core_y.append(content.rival_y[index])
		_alive.append(1)
		_cells.append(0)
		colonies_alive += 1
		var cells: PackedInt32Array = _grid.cells_in_circle(
			content.rival_x[index], content.rival_y[index], content.rival_radius[index]
		)
		for cell: int in cells:
			if _grid.kind[cell] == DishGrid.EMPTY:
				_grid.set_rival(cell, colony_id)
				_cells[index] += 1
				_front.push(cell)


func colony_count() -> int:
	return _alive.size()


func is_colony_alive(colony_id: int) -> bool:
	return colony_id >= 1 and colony_id <= _alive.size() and _alive[colony_id - 1] != 0


func core_position(colony_id: int) -> Vector2:
	return Vector2(_core_x[colony_id - 1], _core_y[colony_id - 1])


func colony_cells(colony_id: int) -> int:
	return _cells[colony_id - 1]


## True when the cell belongs to the tough middle of its colony.
func is_core(cell: int) -> bool:
	var colony_id: int = _grid.colony[cell]
	if colony_id == 0:
		return false
	var at: Vector2 = DishGrid.cell_center(cell)
	return at.distance_to(core_position(colony_id)) <= CORE_RADIUS


## Work a tip has to put into a cell before it gives way.
func toughness(cell: int) -> float:
	if _grid.kind[cell] == DishGrid.ANTIBIOTIC:
		return ANTIBIOTIC_TOUGHNESS
	if _grid.kind[cell] == DishGrid.ICE:
		return FrostField.ICE_TOUGHNESS
	return CORE_TOUGHNESS if is_core(cell) else CELL_TOUGHNESS


## The colony lost one cell to the mycelium.
func cell_taken(colony_id: int) -> void:
	if colony_id >= 1 and colony_id <= _cells.size():
		_cells[colony_id - 1] = maxi(_cells[colony_id - 1] - 1, 0)


## Dissolves a whole colony. With join the cells become mycelium (symbiosis), otherwise
## bare agar. Returns the cells that changed so the sim can grow from them.
func kill_colony(colony_id: int, join: bool, tick: int) -> PackedInt32Array:
	var changed: PackedInt32Array = PackedInt32Array()
	if not is_colony_alive(colony_id):
		return changed
	_alive[colony_id - 1] = 0
	_cells[colony_id - 1] = 0
	colonies_alive -= 1
	for cell: int in DishGrid.CELLS:
		if _grid.colony[cell] != colony_id or _grid.kind[cell] != DishGrid.RIVAL:
			continue
		if join:
			_grid.set_mycelium(cell, 0, tick, true)
		else:
			_grid.clear(cell)
		changed.append(cell)
	return changed


## A toxic mat cannot be bitten. bite_share is what gets through to any other mat.
func step(chamber: UvChamber, toxic: bool = false, bite_share: float = 1.0) -> void:
	_grow_rivals(chamber, 0.0 if toxic else _spec.rival_bite * bite_share)


## Light fed rivals mostly wait while no lamp shines on them.
func _starves(cell: int, chamber: UvChamber) -> bool:
	var at: Vector2 = DishGrid.cell_center(cell)
	return not chamber.lit(at.x, at.y) and not _rng.chance(DARK_GROWTH)


func _grow_rivals(chamber: UvChamber, bite: float) -> void:
	if colonies_alive <= 0 or _spec.rival_growth <= 0.0:
		return
	_growth_budget += _spec.rival_growth
	var cap: int = int(float(_grid.dish_cells) * COLONY_CAP_SHARE)
	var pops: int = 0
	while _growth_budget >= 1.0 and _front.count > 0 and pops < 12:
		pops += 1
		var cell: int = _front.pop()
		if _grid.kind[cell] != DishGrid.RIVAL:
			continue
		var colony_id: int = _grid.colony[cell]
		if not is_colony_alive(colony_id) or _cells[colony_id - 1] >= cap:
			continue
		if _spec.light_rivals and _starves(cell, chamber):
			_front.push(cell)
			continue
		var start: int = _rng.range_int(0, 7)
		for step_index: int in 8:
			var neighbor: int = cell + DishGrid.NEIGHBORS[(start + step_index) & 7]
			var neighbor_kind: int = _grid.kind[neighbor]
			var bites: bool = neighbor_kind == DishGrid.MYCELIUM and _rng.chance(bite)
			if neighbor_kind == DishGrid.EMPTY or bites:
				_grid.set_rival(neighbor, colony_id)
				_cells[colony_id - 1] += 1
				_front.push(neighbor)
				_front.push(cell)
				_growth_budget -= 1.0
				if bites and _rng.chance(0.12):
					var at: Vector2 = DishGrid.cell_center(neighbor)
					_events.add(SimEvents.Kind.BITE, at.x, at.y)
				break
