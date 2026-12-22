class_name StrainDrops
extends RefCounted
## The answer of the lab to a strong colony. At certain shares of the dish a pipette marks a
## spot on the mat and drops a resistant strain there. A burst on the mark catches it in the
## air. Once it is down it eats the mat as fast as the mat grows, and the dish does not fall
## while it stands: reach its core, cut it to pieces or burst next to the core.

const WARNING: int = 105
const MARK_RADIUS: float = 7.0
const STRAIN_RADIUS: float = 6.0
## Extra reach of a burst against the mark and against a core.
const CATCH_REACH: float = 5.0
const CORE_REACH: float = 4.0
const CATCH_SPORES: int = 4
const CATCH_FOOD: float = 25.0
## Share of the dish at which each drop comes, by number of drops.
const MARKS: Dictionary[int, PackedFloat32Array] = {
	0: [], 1: [0.5], 2: [0.34, 0.64], 3: [0.28, 0.48, 0.68]
}
const TRIES: int = 24
## Ticks between two drops while the dish makes its last stand.
const STAND_PAUSE: int = 40

## Where the next one lands. tick is -1 without one.
var mark_at: Vector2 = Vector2.ZERO
var mark_tick: int = -1
## Drops that are used up, and how many of them were caught in the air.
var used: int = 0
var caught: int = 0
## The last stand of a dish without a machine: drops come one after the other.
var raging: bool = false

var _grid: DishGrid
var _spec: DishSpec
var _rng: SimRng
var _events: SimEvents
var _next: int = 0


func _init(grid: DishGrid, spec: DishSpec, rng: SimRng, events: SimEvents) -> void:
	_grid = grid
	_spec = spec
	_rng = rng
	_events = events


## Shares of the dish that call a drop, for the rim.
func marks() -> PackedFloat32Array:
	return MARKS.get(clampi(_spec.strain_drops, 0, 3), PackedFloat32Array())


func is_marked() -> bool:
	return mark_tick >= 0


## Share of the warning that has passed, 0 to 1.
func progress(tick: int) -> float:
	if mark_tick < 0:
		return 0.0
	return clampf(1.0 - float(mark_tick - tick) / float(WARNING), 0.0, 1.0)


## busy says that another enemy has the attention right now: one alarm at a time.
func step(tick: int, busy: bool, threats: DishThreats) -> void:
	if mark_tick >= 0:
		if tick >= mark_tick:
			mark_tick = -1
			threats.land_strain(mark_at.x, mark_at.y, STRAIN_RADIUS)
			_events.add(SimEvents.Kind.STRAIN_LAND, mark_at.x, mark_at.y, 0.0, MARK_RADIUS)
		return
	if raging and threats.strains_alive > 0:
		_next = tick + STAND_PAUSE
	if busy or not _is_due(tick):
		return
	var spot: Vector2 = _find_spot()
	if spot == Vector2.ZERO:
		return
	used += 1
	mark_at = spot
	mark_tick = tick + WARNING
	_events.add(SimEvents.Kind.STRAIN_MARK, spot.x, spot.y, 0.0, MARK_RADIUS)


## A burst reached the mark. True when that stopped the drop.
func catch_at(x: float, y: float, reach: float) -> bool:
	if mark_tick < 0 or mark_at.distance_to(Vector2(x, y)) > reach + CATCH_REACH:
		return false
	_next = mark_tick - WARNING + STAND_PAUSE * 2
	mark_tick = -1
	caught += 1
	return true


func _is_due(tick: int) -> bool:
	if raging:
		return tick >= _next
	var shares: PackedFloat32Array = marks()
	return used < shares.size() and _grid.coverage() >= shares[used]


## Thick mat away from the rim. ZERO when a few tries find none.
func _find_spot() -> Vector2:
	for attempt: int in TRIES:
		var out: Vector2 = Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU))
		var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		spot += out * sqrt(_rng.next_float()) * 66.0
		var dense: int = _grid.count_kind_in_circle(spot.x, spot.y, 5.0, DishGrid.MYCELIUM)
		if dense > 62:
			return spot
	return Vector2.ZERO
