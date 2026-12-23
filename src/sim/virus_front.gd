class_name VirusFront
extends RefCounted
## The virus of the blood agar. A needle marks a spot, then the virus runs from cell to cell
## through connected growth, twice as fast along veins, and kills what it reached a little
## later. It weakens with every step. A cut closes with a scab that neither growth nor virus
## can cross for a while, so a firebreak ahead of the front saves the rest.

const MARK_TICKS: int = 60
const MARK_RADIUS: float = 3.0
## Ticks between two steps of the front through ordinary growth. Veins take half of it.
const STEP_TICKS: int = 6
const SICK_TICKS: int = 55
## A cell counts as a vein from this much flow on.
const VEIN_FLOW: int = 60
const SICK_ENERGY: float = 0.09
const SICK_FOOD: float = 0.05

## False once the injector has no power (dish 6): nothing new, the rest runs its course.
var powered: bool = true
## Steps the virus has left in a cell, 0 for a healthy one.
var sick: PackedByteArray = PackedByteArray()
var sick_cells: int = 0
var mark_at: Vector2 = Vector2.ZERO
## Tick of the injection that is announced, -1 without one.
var mark_tick: int = -1
var outbreaks: int = 0
## Grows with the share of the dish that is taken, 1 at the start.
var pressure: float = 1.0
## Bursts that burned something out, the needle mark included.
var cures: int = 0
## Share of the usual time that the virus needs for a step, below 1 in the last stand.
var haste: float = 1.0

## What the last step gave back with apoptosis.
var energy: float = 0.0
var biomass: float = 0.0

var _grid: DishGrid
var _spec: DishSpec
var _params: RunParams
var _rng: SimRng
var _events: SimEvents
var _immune: PackedByteArray = PackedByteArray()
var _front: PackedInt32Array = PackedInt32Array()
var _front_due: PackedInt32Array = PackedInt32Array()
var _dying: PackedInt32Array = PackedInt32Array()
var _dying_due: PackedInt32Array = PackedInt32Array()
var _dying_from: int = 0
var _scabs: PackedInt32Array = PackedInt32Array()
var _scab_due: PackedInt32Array = PackedInt32Array()
var _scab_from: int = 0
var _wait: float = 0.0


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
	sick.resize(DishGrid.CELLS)
	_immune.resize(DishGrid.CELLS)
	grid.show_symbionts = false


func is_active() -> bool:
	return _spec.virus_period > 0


## True while sick cells are left.
func is_running() -> bool:
	return sick_cells > 0


func is_sick(cell: int) -> bool:
	return is_active() and sick[cell] != 0


## Share of the warning that has passed, 0 to 1.
func mark_progress(tick: int) -> float:
	if mark_tick < 0:
		return 0.0
	return clampf(1.0 - float(mark_tick - tick) / float(MARK_TICKS), 0.0, 1.0)


func step(tick: int, front: CellQueue) -> void:
	energy = 0.0
	biomass = 0.0
	if not is_active():
		return
	_step_needle(tick)
	_step_front(tick)
	_step_dying(tick, front)
	_open_scabs(tick, front)


## The injector of the lab works in shifts. The first needle comes soon after the start.
func set_power(on: bool) -> void:
	powered = on
	mark_tick = -1
	hurry(0.6)


## The last stand: no more single needles, and a strain that is much faster.
func run_wild(share: float) -> void:
	powered = false
	mark_tick = -1
	haste = share


## The virus gets in at a spot. No cell is immune to the strain of the last stand.
func break_out(at: Vector2, strength: int, tick: int) -> void:
	if not is_active():
		return
	outbreaks += 1
	if haste < 1.0:
		_immune.fill(0)
	for cell: int in _grid.cells_in_circle(at.x, at.y, MARK_RADIUS):
		_infect(cell, strength, tick, 1.0)


## Brings the next needle closer: share of the wait that is over.
func hurry(share: float) -> void:
	_wait = maxf(_wait, float(_spec.virus_period) * share)


## The cut cells close with a scab. Sick ones are cut out for good.
func seal(cells: PackedInt32Array, tick: int) -> void:
	if not is_active():
		return
	for cell: int in cells:
		if _grid.kind[cell] != DishGrid.EMPTY:
			continue
		_grid.set_scab(cell)
		_scabs.append(cell)
		_scab_due.append(tick + _params.scab_ticks)


## A burst burns the sickness out of a circle. Returns how many cells were sick.
func burn_out(x: float, y: float, reach: float) -> int:
	if not is_active():
		return 0
	var cured: int = 0
	for cell: int in _grid.cells_in_circle(x, y, reach):
		if sick[cell] != 0:
			_heal(cell)
			cured += 1
	if mark_tick >= 0 and mark_at.distance_to(Vector2(x, y)) <= reach:
		mark_tick = -1
		cured += 1
	cures += 1 if cured > 0 else 0
	return cured


## The cell is no mycelium any more, whatever the reason.
func forget(cell: int) -> void:
	if is_active() and sick[cell] != 0:
		_heal(cell)


func _heal(cell: int) -> void:
	sick[cell] = 0
	sick_cells -= 1
	_grid.set_sick(cell, false)


func _step_needle(tick: int) -> void:
	if mark_tick >= 0:
		if tick < mark_tick:
			return
		mark_tick = -1
		if not powered:
			return
		break_out(mark_at, int(float(_spec.virus_reach) * pressure * _params.virus_share), tick)
		_events.add(SimEvents.Kind.OUTBREAK, mark_at.x, mark_at.y)
		return
	_wait += pressure
	if not powered or _wait < float(_spec.virus_period):
		return
	_wait = 0.0
	for attempt: int in 14:
		var turn: float = _rng.range_float(0.0, TAU)
		var reach: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 10.0)
		var x: float = DishGrid.CENTER + cos(turn) * reach
		var y: float = DishGrid.CENTER + sin(turn) * reach
		if _grid.kind[DishGrid.index_of(x, y)] != DishGrid.MYCELIUM:
			continue
		mark_at = Vector2(x, y)
		mark_tick = tick + MARK_TICKS
		_events.add(SimEvents.Kind.NEEDLE, x, y)
		return


## far is the way to this cell, longer over a corner, so the front stays round.
func _infect(cell: int, strength: int, tick: int, far: float) -> void:
	if strength <= 0 or _grid.kind[cell] != DishGrid.MYCELIUM or sick[cell] != 0:
		return
	if _immune[cell] != 0:
		return
	sick[cell] = mini(strength, 255)
	sick_cells += 1
	_grid.set_sick(cell, true)
	var wait: float = float(STEP_TICKS) * haste * _params.virus_delay * far
	wait *= _rng.range_float(0.55, 1.45)
	if _grid.flow[cell] >= VEIN_FLOW:
		wait *= 0.5
	_front.append(cell)
	_front_due.append(tick + maxi(int(wait + _rng.next_float()), 1))
	_dying.append(cell)
	_dying_due.append(tick + SICK_TICKS)


func _step_front(tick: int) -> void:
	var waiting: PackedInt32Array = _front
	var due: PackedInt32Array = _front_due
	if waiting.is_empty():
		return
	_front = PackedInt32Array()
	_front_due = PackedInt32Array()
	for index: int in waiting.size():
		var cell: int = waiting[index]
		if sick[cell] == 0 or _grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		if due[index] > tick:
			_front.append(cell)
			_front_due.append(due[index])
			continue
		var left: int = sick[cell] - 1
		for offset: int in DishGrid.NEIGHBORS:
			var corner: bool = offset % DishGrid.SIZE != 0 and absi(offset) != 1
			_infect(cell + offset, left, tick, 1.5 if corner else 1.0)


func _step_dying(tick: int, front: CellQueue) -> void:
	while _dying_from < _dying.size() and _dying_due[_dying_from] <= tick:
		var cell: int = _dying[_dying_from]
		_dying_from += 1
		if sick[cell] == 0:
			continue
		_heal(cell)
		if _grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		if _params.rule_memory:
			_immune[cell] = 1
		if _params.rule_apoptosis:
			energy += SICK_ENERGY
			biomass += SICK_FOOD
		_grid.clear(cell)
		for offset: int in DishGrid.NEIGHBORS:
			if _grid.kind[cell + offset] == DishGrid.MYCELIUM:
				front.push(cell + offset)
		if _rng.chance(0.06):
			var at: Vector2 = DishGrid.cell_center(cell)
			_events.add(SimEvents.Kind.ROT, at.x, at.y)
	if _dying_from > 4000:
		_dying = _dying.slice(_dying_from)
		_dying_due = _dying_due.slice(_dying_from)
		_dying_from = 0


func _open_scabs(tick: int, front: CellQueue) -> void:
	while _scab_from < _scabs.size() and _scab_due[_scab_from] <= tick:
		var cell: int = _scabs[_scab_from]
		_scab_from += 1
		if _grid.kind[cell] != DishGrid.SCAB:
			continue
		_grid.clear(cell)
		for offset: int in DishGrid.NEIGHBORS:
			if _grid.kind[cell + offset] == DishGrid.MYCELIUM:
				front.push(cell + offset)
