class_name UvChamber
extends RefCounted
## The light of the second dish. Lamps sweep and burn, parasol plates throw a shadow that
## is safe ground, sun blooms are food that opens only in the light, and flash marks warn
## before they scorch a circle. In a dish without a lamp every call is a cheap no.

const BLOOM_TICKS: int = 60
const FLASH_WARNING: int = 80
const FLASH_RADIUS: float = 12.0
## Spores and biomass a burst inside a flash mark gives on top.
const ESCAPE_SPORES: int = 3
const ESCAPE_BIOMASS: float = 12.0
const PHOTO_ENERGY: float = 0.12
const ASH_CHANCE: float = 0.02
const SPIN_UP: float = 0.7

var angle: float = 0.0
## Width of one lamp wedge after mutations.
var width: float = 0.0
## Grows with the share of the dish that is taken, 1 at the start.
var pressure: float = 1.0
## Above 0 while the dish makes its last stand: the lamps race.
var fury: float = 0.0
## Tick until which a bloom stays open, by node. 0 means closed.
var open_until: PackedInt32Array = PackedInt32Array()
## The marked circle that flashes next. flash_tick is -1 when there is none.
var flash_at: Vector2 = Vector2.ZERO
var flash_tick: int = -1

## What the last step did to the colony, read by DishSim right after the step.
var opened: PackedInt32Array = PackedInt32Array()
var ash: PackedVector2Array = PackedVector2Array()
var energy: float = 0.0
var flash_hits: int = 0

var _grid: DishGrid
var _spec: DishSpec
var _params: RunParams
var _content: DishContent
var _rng: SimRng
var _events: SimEvents
var _burn_budget: float = 0.0
var _flash_wait: float = 0.0
var _off: bool = false
var _full_width: float = 0.0
var _shade_angle: PackedFloat32Array = PackedFloat32Array()
var _shade_from: PackedFloat32Array = PackedFloat32Array()
var _shade_half: PackedFloat32Array = PackedFloat32Array()


func _init(
	grid: DishGrid,
	spec: DishSpec,
	params: RunParams,
	content: DishContent,
	rng: SimRng,
	events: SimEvents
) -> void:
	_grid = grid
	_spec = spec
	_params = params
	_content = content
	_rng = rng
	_events = events
	open_until.resize(content.node_count())
	if not is_active():
		return
	_full_width = spec.uv_width * params.lamp_width
	width = _full_width
	angle = rng.range_float(0.0, TAU)
	for shade: int in content.shade_count():
		var wedge: Vector3 = DishLayout.shadow_of(content, shade)
		_shade_angle.append(wedge.x)
		_shade_from.append(wedge.y)
		_shade_half.append(wedge.z * params.shade_width)


func is_active() -> bool:
	return _spec.uv_width > 0.0


## The lamp of the lab goes out after its shift, and for good without its power line.
func set_power(on: bool) -> void:
	width = _full_width if on else 0.0
	flash_tick = -1
	_off = not on


func shadow_count() -> int:
	return _shade_angle.size()


## Angle, start distance and half width of one shadow, for the shader.
func shadow(index: int) -> Vector3:
	return Vector3(_shade_angle[index], _shade_from[index], _shade_half[index])


func in_shadow(x: float, y: float) -> bool:
	if _shade_angle.is_empty():
		return false
	var dx: float = x - DishGrid.CENTER
	var dy: float = y - DishGrid.CENTER
	return _shaded(atan2(dy, dx), sqrt(dx * dx + dy * dy))


## The same for a point that is already known by its angle and its distance from the middle.
func _shaded(at: float, reach: float) -> bool:
	for shade: int in _shade_angle.size():
		if reach < _shade_from[shade]:
			continue
		if absf(angle_difference(at, _shade_angle[shade])) < _shade_half[shade]:
			return true
	return false


## True when a lamp shines on this point right now.
func lit(x: float, y: float) -> bool:
	if width <= 0.0:
		return false
	var at: float = atan2(y - DishGrid.CENTER, x - DishGrid.CENTER)
	for lamp: int in _spec.uv_lamps:
		var center: float = angle + TAU * float(lamp) / float(_spec.uv_lamps)
		if absf(angle_difference(at, center)) < width * 0.5:
			return not in_shadow(x, y)
	return false


func is_open(node: int, tick: int) -> bool:
	return _content.node_bloom[node] == 0 or tick < open_until[node]


func in_flash(x: float, y: float) -> bool:
	return flash_tick >= 0 and flash_at.distance_to(Vector2(x, y)) <= FLASH_RADIUS


## Share of the warning that has passed, 0 to 1.
func flash_progress(tick: int) -> float:
	if flash_tick < 0:
		return 0.0
	return clampf(1.0 - float(flash_tick - tick) / float(FLASH_WARNING), 0.0, 1.0)


func step(tick: int, front: CellQueue, alive: PackedByteArray) -> void:
	opened.clear()
	ash.clear()
	energy = 0.0
	flash_hits = 0
	if not is_active() or _off:
		return
	angle = wrapf(angle + _spec.uv_speed * (1.0 + fury * SPIN_UP), 0.0, TAU)
	_burn(front)
	_open_blooms(tick, alive)
	_step_flash(tick, front)


## The lamps scorch random mycelium cells inside their wedges. Rays that the pigment stops are
## not thrown at all: they only count for the energy, which saves most of the work of a tick.
func _burn(front: CellQueue) -> void:
	var immune: bool = _params.uv_resist >= 1.0
	var let_in: float = 1.0 if immune else 1.0 - _params.uv_resist
	var photo: float = PHOTO_ENERGY * _params.uv_resist / let_in if _params.rule_photo else 0.0
	_burn_budget += _spec.uv_burn * _params.lamp_width * pressure * let_in
	while _burn_budget >= 1.0:
		_burn_budget -= 1.0
		var distance: float = sqrt(_rng.next_float()) * DishGrid.RADIUS
		var lamp: int = _rng.range_int(0, _spec.uv_lamps - 1)
		var at: float = angle + TAU * float(lamp) / float(_spec.uv_lamps)
		at += _rng.range_float(-0.5, 0.5) * width
		var x: float = DishGrid.CENTER + cos(at) * distance
		var y: float = DishGrid.CENTER + sin(at) * distance
		var cell: int = DishGrid.index_of(x, y)
		if _grid.kind[cell] != DishGrid.MYCELIUM or _shaded(at, distance):
			continue
		energy += photo
		if immune:
			continue
		_scorch(cell, front)
		if _rng.chance(0.1):
			_events.add(SimEvents.Kind.BURN, x, y)
		if _params.rule_ash and _rng.chance(ASH_CHANCE):
			ash.append(Vector2(x, y))


func _scorch(cell: int, front: CellQueue) -> void:
	_grid.clear(cell)
	for offset: int in DishGrid.NEIGHBORS:
		if _grid.kind[cell + offset] == DishGrid.MYCELIUM:
			front.push(cell + offset)


func _open_blooms(tick: int, alive: PackedByteArray) -> void:
	for node: int in mini(_content.node_count(), open_until.size()):
		if _content.node_bloom[node] == 0 or alive[node] == 0:
			continue
		if not lit(_content.node_x[node], _content.node_y[node]):
			continue
		if tick >= open_until[node]:
			_events.add(SimEvents.Kind.BLOOM, _content.node_x[node], _content.node_y[node])
		open_until[node] = tick + BLOOM_TICKS + _params.bloom_ticks
		opened.append(node)


func _step_flash(tick: int, front: CellQueue) -> void:
	if _spec.flash_period <= 0:
		return
	if flash_tick < 0:
		_flash_wait += pressure
		if _flash_wait >= float(_spec.flash_period):
			_flash_wait = 0.0
			_mark_flash(tick)
		return
	if tick < flash_tick:
		return
	for cell: int in _grid.cells_in_circle(flash_at.x, flash_at.y, FLASH_RADIUS):
		if _grid.kind[cell] == DishGrid.MYCELIUM:
			flash_hits += 1
			if not _rng.chance(_params.uv_resist * 0.6):
				_scorch(cell, front)
	_events.add(SimEvents.Kind.FLASH, flash_at.x, flash_at.y, float(flash_hits), FLASH_RADIUS)
	flash_tick = -1


## Aims at a spot the colony holds. Without one after a few tries it skips this round.
func _mark_flash(tick: int) -> void:
	for attempt: int in 14:
		var at: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - FLASH_RADIUS)
		var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		spot += Vector2.RIGHT.rotated(at) * distance
		if _grid.kind[DishGrid.index_of(spot.x, spot.y)] != DishGrid.MYCELIUM:
			continue
		flash_at = spot
		flash_tick = tick + FLASH_WARNING
		_events.add(SimEvents.Kind.FLASH_MARK, spot.x, spot.y, 0.0, FLASH_RADIUS)
		return
