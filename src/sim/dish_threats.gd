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
## A resistant strain: its core is tougher, and it grows with the mat it eats.
const STRAIN_CORE: float = 9.0
const STRAIN_PACE: float = 0.7
const STRAIN_ANSWER: float = 0.2
const STRAIN_BITE: float = 0.75
const TIPS_PULLED: float = 2.5
## The queen of the last stand may swallow this share of the dish.
const QUEEN_CAP_SHARE: float = 0.26

var colonies_alive: int = 0
## Resistant strains that stand on the dish. It cannot fall before they do.
var strains_alive: int = 0
## Number of the queen's colony, 0 without one, and how many cells she eats per tick.
var queen: int = 0
var queen_pace: float = 0.0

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
var _strain: PackedByteArray = PackedByteArray()
var _strain_front: CellQueue = CellQueue.new(DishGrid.CELLS)
var _strain_budget: float = 0.0
var _queen_front: CellQueue = CellQueue.new(DishGrid.CELLS)
var _queen_budget: float = 0.0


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
		_strain.append(0)
		colonies_alive += 1
		var cells: PackedInt32Array = _grid.cells_in_circle(
			content.rival_x[index], content.rival_y[index], content.rival_radius[index]
		)
		for cell: int in cells:
			if _grid.kind[cell] == DishGrid.EMPTY:
				_grid.set_rival(cell, colony_id)
				_cells[index] += 1
				_front.push(cell)


## What a chewing tip gets done. Only pulled tips get into the core of a strain.
func grip(cell: int, bite: float) -> float:
	if bite <= 1.0 and is_core(cell) and is_strain(_grid.colony[cell]):
		return 0.0
	return bite


## A strain comes down on the mat and takes the ground it lands on.
func land_strain(x: float, y: float, radius: float) -> void:
	_core_x.append(x)
	_core_y.append(y)
	_alive.append(1)
	_cells.append(0)
	_strain.append(1)
	colonies_alive += 1
	strains_alive += 1
	var colony_id: int = _alive.size()
	for cell: int in _grid.cells_in_circle(x, y, radius):
		_grid.set_rival(cell, colony_id)
		_cells[colony_id - 1] += 1
		_strain_front.push(cell)


## The queen comes down like a strain, but the ring does not wait for her: she cannot be killed.
## Returns the number of her colony.
func land_queen(x: float, y: float, radius: float) -> int:
	land_strain(x, y, radius)
	strains_alive -= 1
	queen = _alive.size()
	for cell: int in _grid.cells_in_circle(x, y, radius):
		_queen_front.push(cell)
	return queen


## Tears off everything of a colony that is farther from its core than radius, and closes the
## core again. Returns the cells that came free.
func shrink(colony_id: int, radius: float) -> PackedInt32Array:
	var freed: PackedInt32Array = PackedInt32Array()
	var core: Vector2 = core_position(colony_id)
	# Row by row over the bytes: a walk over every cell of the dish would cost a frame.
	var cell: int = _grid.colony.find(colony_id)
	while cell >= 0:
		if _grid.kind[cell] == DishGrid.RIVAL:
			if DishGrid.cell_center(cell).distance_to(core) > radius:
				_free(cell, colony_id)
				freed.append(cell)
		cell = _grid.colony.find(colony_id, cell + 1)
	for inner: int in _grid.cells_in_circle(core.x, core.y, radius):
		if _grid.colony[inner] != colony_id:
			_grid.set_rival(inner, colony_id)
			_cells[colony_id - 1] += 1
		_queen_front.push(inner)
	return freed


func is_strain(colony_id: int) -> bool:
	return colony_id >= 1 and colony_id <= _strain.size() and _strain[colony_id - 1] != 0


## The living strain whose core is closest to a point and within reach, 0 without one.
func strain_near(x: float, y: float, reach: float) -> int:
	var best: float = reach
	var found: int = 0
	for index: int in _alive.size():
		if _alive[index] == 0 or _strain[index] == 0 or index + 1 == queen:
			continue
		var distance: float = Vector2(_core_x[index], _core_y[index]).distance_to(Vector2(x, y))
		if distance <= best:
			best = distance
			found = index + 1
	return found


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
	if not is_core(cell):
		return CELL_TOUGHNESS
	return STRAIN_CORE if is_strain(_grid.colony[cell]) else CORE_TOUGHNESS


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
	strains_alive -= int(_strain[colony_id - 1])
	for cell: int in DishGrid.CELLS:
		if _grid.colony[cell] != colony_id or _grid.kind[cell] != DishGrid.RIVAL:
			continue
		if join:
			_grid.set_mycelium(cell, 0, tick, true)
		else:
			_grid.clear(cell)
		changed.append(cell)
	return changed


## Cuts rivals along a stroke. The blade slides off a core, and what no longer hangs on its
## core dies. Returns the cells that came free.
func sever(from: Vector2, to: Vector2, blade: float) -> PackedInt32Array:
	var freed: PackedInt32Array = PackedInt32Array()
	if _grid.rival_cells <= 0:
		return freed
	var hurt: PackedInt32Array = PackedInt32Array()
	var samples: int = maxi(ceili(from.distance_to(to) * 1.5), 1)
	for sample: int in samples + 1:
		var at: Vector2 = from.lerp(to, float(sample) / float(samples))
		for cell: int in _grid.cells_in_circle(at.x, at.y, blade):
			if _grid.kind[cell] != DishGrid.RIVAL or is_core(cell):
				continue
			var colony_id: int = _grid.colony[cell]
			if not hurt.has(colony_id):
				hurt.append(colony_id)
			_free(cell, colony_id)
			freed.append(cell)
	for colony_id: int in hurt:
		freed.append_array(_drop_loose(colony_id))
	return freed


## Everything of a colony that has lost the way to its core.
func _drop_loose(colony_id: int) -> PackedInt32Array:
	var held: Dictionary[int, bool] = {}
	var open: PackedInt32Array = PackedInt32Array()
	var core: Vector2 = core_position(colony_id)
	for cell: int in _grid.cells_in_circle(core.x, core.y, CORE_RADIUS + 0.5):
		if _grid.colony[cell] == colony_id and _grid.kind[cell] == DishGrid.RIVAL:
			held[cell] = true
			open.append(cell)
	var at: int = 0
	while at < open.size():
		for offset: int in [-1, 1, -DishGrid.SIZE, DishGrid.SIZE]:
			var next: int = open[at] + offset
			if held.has(next) or _grid.kind[next] != DishGrid.RIVAL:
				continue
			if _grid.colony[next] == colony_id:
				held[next] = true
				open.append(next)
		at += 1
	var loose: PackedInt32Array = PackedInt32Array()
	if open.size() >= _cells[colony_id - 1]:
		return loose
	for cell: int in DishGrid.CELLS:
		if _grid.colony[cell] == colony_id and _grid.kind[cell] == DishGrid.RIVAL:
			if not held.has(cell):
				_free(cell, colony_id)
				loose.append(cell)
	return loose


func _free(cell: int, colony_id: int) -> void:
	_grid.clear(cell)
	cell_taken(colony_id)


## A toxic mat cannot be bitten by an ordinary rival. bite_share is what gets through to any
## mat. mat_rate is how fast the colony grows right now: strains keep pace with it.
func step(
	chamber: UvChamber, toxic: bool = false, bite_share: float = 1.0, mat_rate: float = 0.0
) -> void:
	_grow_rivals(chamber, 0.0 if toxic else _spec.rival_bite * bite_share)
	_grow_strains(minf(bite_share, 1.3) * STRAIN_BITE, mat_rate)
	_grow_queen()


## She eats her way outward through everything but the glass.
func _grow_queen() -> void:
	if queen == 0 or queen_pace <= 0.0:
		return
	_queen_budget = minf(_queen_budget + queen_pace, queen_pace * 2.0)
	var cap: int = int(float(_grid.dish_cells) * QUEEN_CAP_SHARE)
	var pops: int = int(_queen_budget) * 4
	while _queen_budget >= 1.0 and _queen_front.count > 0 and pops > 0:
		pops -= 1
		var cell: int = _queen_front.pop()
		if _grid.kind[cell] != DishGrid.RIVAL or _grid.colony[cell] != queen:
			continue
		if _cells[queen - 1] >= cap:
			_queen_front.push(cell)
			return
		var start: int = _rng.range_int(0, 7)
		for step_index: int in 8:
			var neighbor: int = cell + DishGrid.NEIGHBORS[(start + step_index) & 7]
			var kind: int = _grid.kind[neighbor]
			if kind != DishGrid.EMPTY and kind != DishGrid.MYCELIUM:
				continue
			_grid.set_rival(neighbor, queen)
			_cells[queen - 1] += 1
			_queen_budget -= 1.0
			_queen_front.push(neighbor)
			_queen_front.push(cell)
			break


func _grow_strains(bite: float, mat_rate: float) -> void:
	if strains_alive <= 0:
		return
	_strain_budget += (STRAIN_PACE + STRAIN_ANSWER * mat_rate) * float(strains_alive)
	_strain_budget = minf(_strain_budget, 40.0)
	var cap: int = int(float(_grid.dish_cells) * COLONY_CAP_SHARE)
	var pops: int = 0
	while _strain_budget >= 1.0 and _strain_front.count > 0 and pops < 60:
		pops += 1
		var cell: int = _strain_front.pop()
		var colony_id: int = _grid.colony[cell]
		if _grid.kind[cell] != DishGrid.RIVAL or not is_strain(colony_id) or colony_id == queen:
			continue
		if _cells[colony_id - 1] >= cap:
			_strain_front.push(cell)
			_strain_budget -= 1.0
			continue
		var start: int = _rng.range_int(0, 7)
		for step_index: int in 8:
			var neighbor: int = cell + DishGrid.NEIGHBORS[(start + step_index) & 7]
			var kind: int = _grid.kind[neighbor]
			if kind != DishGrid.EMPTY and kind != DishGrid.MYCELIUM:
				continue
			_strain_front.push(cell)
			_strain_budget -= 1.0
			if kind == DishGrid.MYCELIUM and not _rng.chance(bite):
				break
			_grid.set_rival(neighbor, colony_id)
			_cells[colony_id - 1] += 1
			_strain_front.push(neighbor)
			if _rng.chance(0.02):
				var at: Vector2 = DishGrid.cell_center(neighbor)
				_events.add(SimEvents.Kind.BITE, at.x, at.y)
			break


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
