class_name FrostField
extends RefCounted
## The cold room. Heat coils under the dish take turns: near the warm one the colony grows at
## full speed, away from it at a crawl. Ice crystals grow in from the rim and bury the
## colony. They melt where a coil is warm and shatter next to a burst. In a dish without
## cold every call is a cheap no.

const COIL_RING: float = 46.0
## Ticks a coil needs to warm up, and to cool down after its turn.
const FADE_TICKS: int = 45
## Width of the soft edge of a warm circle.
const EDGE: float = 9.0
const SHATTER: float = 12.0
## Work a tip puts into one cell of ice.
const ICE_TOUGHNESS: float = 3.0
## Ice never holds more than this share of the dish.
const ICE_CAP_SHARE: float = 0.3
const MELT_TRIES: int = 60
const BRANCH_CHANCE: float = 0.16
## Growth that is this old withstands the ice with the old wood mutation.
const OLD_TICKS: int = 150
## A crystal grows along one of these eight directions, in turning order.
const TURNS: PackedInt32Array = [
	1,
	DishGrid.SIZE + 1,
	DishGrid.SIZE,
	DishGrid.SIZE - 1,
	-1,
	-DishGrid.SIZE - 1,
	-DishGrid.SIZE,
	-DishGrid.SIZE + 1
]

## False once its power line is cut (dish 6): no cold, no new ice, and the rest melts.
var powered: bool = true
## True in the last stand: glaciers come instead of new crystals (StandGlaciers).
var glaciers: bool = false
var coil_x: PackedFloat32Array = PackedFloat32Array()
var coil_y: PackedFloat32Array = PackedFloat32Array()
## 0 cold to 1 warm, by coil.
var heat: PackedFloat32Array = PackedFloat32Array()
var radius: float = 0.0
## Grows with the share of the dish that is taken, 1 at the start.
var pressure: float = 1.0
var ice_cells: int = 0
## Bursts that broke ice in this run.
var shattered: int = 0

var _grid: DishGrid
var _spec: DishSpec
var _params: RunParams
var _rng: SimRng
var _events: SimEvents
var _fronts: PackedInt32Array = PackedInt32Array()
var _turns: PackedInt32Array = PackedInt32Array()
var _budget: float = 0.0
## Tick from which the coils count their turns, and the coil that was first.
var _turn_from: int = 0
var _turn_first: int = 0


func _init(
	grid: DishGrid, spec: DishSpec, params: RunParams, rng: SimRng, events: SimEvents
) -> void:
	_grid = grid
	_spec = spec
	_params = params
	_rng = rng
	_events = events
	if not is_active():
		return
	radius = spec.coil_radius * params.coil_radius
	var turn: float = rng.range_float(0.0, TAU)
	for coil: int in spec.coils:
		var at: float = turn + TAU * float(coil) / float(spec.coils)
		coil_x.append(DishGrid.CENTER + cos(at) * COIL_RING)
		coil_y.append(DishGrid.CENTER + sin(at) * COIL_RING)
		heat.append(1.0 if coil == 0 else 0.0)


func is_active() -> bool:
	return _spec.cold > 0.0


func is_cold() -> bool:
	return powered and is_active()


## The cooling of the lab works in shifts. Every shift starts with the next coil.
func set_power(on: bool, tick: int) -> void:
	if on and not powered and _spec.coils > 0:
		_turn_first = (warm_coil(tick) + 1) % _spec.coils
		_turn_from = tick
	powered = on


## The coil whose turn it is.
func warm_coil(tick: int) -> int:
	@warning_ignore("integer_division")
	return (_turn_first + (tick - _turn_from) / _spec.coil_ticks) % maxi(_spec.coils, 1)


## Share of its turn the warm coil still has, 1 to 0.
func turn_left(tick: int) -> float:
	return 1.0 - float((tick - _turn_from) % _spec.coil_ticks) / float(_spec.coil_ticks)


## 1 inside a warm circle, 0 out in the cold.
func warmth(x: float, y: float) -> float:
	var best: float = 0.0
	for coil: int in heat.size():
		if heat[coil] <= 0.0:
			continue
		var dx: float = x - coil_x[coil]
		var dy: float = y - coil_y[coil]
		var reach: float = radius - sqrt(dx * dx + dy * dy)
		best = maxf(best, heat[coil] * clampf(reach / EDGE + 0.5, 0.0, 1.0))
	return best


## How fast growth is at a point, 1 for full speed.
func pace(x: float, y: float) -> float:
	if not is_cold():
		return 1.0
	return 1.0 - _spec.cold * _params.cold_share * (1.0 - warmth(x, y))


func step(tick: int, front: CellQueue) -> void:
	if not is_active():
		return
	var warm: int = warm_coil(tick)
	for coil: int in heat.size():
		var goal: float = 1.0 if powered and coil == warm else 0.0
		heat[coil] = move_toward(heat[coil], goal, 1.0 / float(FADE_TICKS))
	_melt(front)
	if not powered or _spec.ice_growth <= 0.0:
		return
	if glaciers:
		return
	if tick % _spec.ice_period == 0:
		_seed_ice()
	_budget += _spec.ice_growth * pressure
	while _budget >= 1.0:
		_budget -= 1.0
		_grow_ice()


## Breaks the ice around a point. Returns the number of cells that came free.
func shatter(x: float, y: float, reach: float, front: CellQueue, by_hand: bool = true) -> int:
	if ice_cells <= 0:
		return 0
	var broken: int = 0
	for cell: int in _grid.cells_in_circle(x, y, reach):
		if _grid.kind[cell] == DishGrid.ICE:
			_free(cell, front)
			broken += 1
	if broken > 0:
		shattered += int(by_hand)
		_events.add(SimEvents.Kind.ICE_BREAK, x, y, float(broken), reach)
	return broken


## Ice of the last stand: it takes any growth, but not the warm ground over a coil. Growth that
## is armored against ice lets less of it through.
func bury(cell: int) -> void:
	var at: Vector2 = DishGrid.cell_center(cell)
	if warmth(at.x, at.y) > 0.6:
		return
	if _params.ice_share >= 1.0 or _rng.chance(0.55 + 0.45 * _params.ice_share):
		_freeze(cell, -1)


## A tip chewed through one cell.
func cell_taken() -> void:
	ice_cells = maxi(ice_cells - 1, 0)


func _seed_ice() -> void:
	for seed_index: int in _spec.ice_seeds:
		var at: float = _rng.range_float(0.0, TAU)
		var x: float = DishGrid.CENTER + cos(at) * (DishGrid.RADIUS - 1.5)
		var y: float = DishGrid.CENTER + sin(at) * (DishGrid.RADIUS - 1.5)
		if warmth(x, y) > 0.3:
			continue
		var inward: int = posmod(roundi((at + PI) / TAU * 8.0), 8)
		_freeze(DishGrid.index_of(x, y), inward)
		_events.add(SimEvents.Kind.ICE_SEED, x, y)


## One growing point moves on: mostly straight ahead, now and then it splits like frost on
## a window.
func _grow_ice() -> void:
	if _fronts.is_empty() or ice_cells >= int(float(_grid.dish_cells) * ICE_CAP_SHARE):
		return
	var index: int = _rng.pick_index(_fronts.size())
	var cell: int = _fronts[index]
	var turn: int = _turns[index]
	if _grid.kind[cell] != DishGrid.ICE:
		_drop_front(index)
		return
	var next: int = cell + TURNS[turn]
	if not _can_freeze(next):
		if _rng.chance(0.3):
			_drop_front(index)
		return
	_fronts[index] = next
	_freeze(next, -1)
	# Thick stems, thin tips.
	var side: int = cell + TURNS[(turn + 2) & 7]
	if _rng.chance(0.55) and _can_freeze(side):
		_freeze(side, -1)
	if _rng.chance(BRANCH_CHANCE):
		_fronts.append(next)
		_turns.append((turn + (1 if _rng.chance(0.5) else 7)) & 7)
	if _rng.chance(0.012):
		_drop_front(index)


func _drop_front(index: int) -> void:
	_fronts.remove_at(index)
	_turns.remove_at(index)


func _can_freeze(cell: int) -> bool:
	var kind: int = _grid.kind[cell]
	if kind != DishGrid.EMPTY and kind != DishGrid.MYCELIUM:
		return false
	var at: Vector2 = DishGrid.cell_center(cell)
	if warmth(at.x, at.y) > 0.25:
		return false
	if kind == DishGrid.EMPTY:
		return true
	if _params.rule_old_wood and _grid.age_of(cell, _grid.now) > OLD_TICKS:
		return false
	return _params.ice_share >= 1.0 or _rng.chance(_params.ice_share)


## turn is the direction of a new growing point, -1 for a cell that only thickens.
func _freeze(cell: int, turn: int) -> void:
	if _grid.kind[cell] == DishGrid.WALL or _grid.kind[cell] == DishGrid.ICE:
		return
	_grid.set_ice(cell)
	ice_cells += 1
	if turn >= 0:
		_fronts.append(cell)
		_turns.append(turn)


## Random spots inside the warm circles lose their ice, all of them once the power is gone.
func _melt(front: CellQueue) -> void:
	if ice_cells <= 0:
		return
	for attempt: int in MELT_TRIES:
		var at: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * DishGrid.RADIUS
		var x: float = DishGrid.CENTER + cos(at) * distance
		var y: float = DishGrid.CENTER + sin(at) * distance
		var cell: int = DishGrid.index_of(x, y)
		if _grid.kind[cell] != DishGrid.ICE:
			continue
		if powered and warmth(x, y) < 0.5:
			continue
		for near: int in _grid.cells_in_circle(x, y, 1.6):
			if _grid.kind[near] == DishGrid.ICE:
				_free(near, front)


func _free(cell: int, front: CellQueue) -> void:
	_grid.clear(cell)
	ice_cells = maxi(ice_cells - 1, 0)
	for offset: int in DishGrid.NEIGHBORS:
		if _grid.kind[cell + offset] == DishGrid.MYCELIUM:
			front.push(cell + offset)
