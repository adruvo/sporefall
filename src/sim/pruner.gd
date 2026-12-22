class_name Pruner
extends RefCounted
## What a cut is worth. Old mycelium holds sap and veins hold twice as much; young growth
## holds none. Every SAP_PER_SHOOT of sap freed by one stroke pushes a new tip out of the
## growing edge and starts a surge in which the whole colony grows faster. A cut cell has to
## grow back and age before it pays again, and cutting while a surge runs wounds the colony
## and shortens the surge: one good cut beats hacking away blindly.

const RIPE_TICKS: int = 90
const VEIN_FLOW: int = 40
const SAP_PER_SHOOT: int = 9
const SURGE_PER_SHOOT: float = 24.0
const MAX_SURGE: float = 165.0
const SPREAD_BOOST: float = 2.0
const SPEED_BOOST: float = 1.3
const BLADE: float = 1.3
## A swipe reaches the sim in many small pieces; this long they count as one cut.
const STROKE_TICKS: int = 15
## Ticks of surge that every cell cut during a surge costs.
const WOUND: float = 3.0

## Ticks of surge that are left.
var surge: float = 0.0
## The same rush after a bite of food (glutton). It never spoils a cut.
var rush: float = 0.0
## Sap freed since the last shoot.
var sap: int = 0
## Sap freed in the whole run.
var total_sap: int = 0

var _grid: DishGrid
var _feed: float = 1.0
var _length: float = 1.0
var _blade: float = BLADE
var _stroke_until: int = -1
var _last_cut: int = -STROKE_TICKS


func _init(grid: DishGrid, feed: float, length: float = 1.0, blade: float = 1.0) -> void:
	_grid = grid
	_feed = feed
	_length = length
	_blade = BLADE * blade


func is_surging() -> bool:
	return surge > 0.0 or rush > 0.0


## False while a surge runs, except for the rest of the stroke that started it.
func is_ready(tick: int) -> bool:
	return surge <= 0.0 or tick <= _stroke_until


func feed_rush(ticks: float) -> void:
	rush = maxf(rush, ticks)


func step() -> void:
	surge = maxf(surge - 1.0, 0.0)
	rush = maxf(rush - 1.0, 0.0)


## Sap in one cell: 0 when it is young or not mycelium.
func sap_of(cell: int, tick: int) -> int:
	if _grid.age_of(cell, tick) < RIPE_TICKS:
		return 0
	return 2 if _grid.flow[cell] >= VEIN_FLOW else 1


## Mycelium cells under a stroke, each once.
func cells_under(from: Vector2, to: Vector2) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	var samples: int = maxi(ceili(from.distance_to(to) * 1.5), 1)
	for sample: int in samples + 1:
		var at: Vector2 = from.lerp(to, float(sample) / float(samples))
		for cell: int in _grid.cells_in_circle(at.x, at.y, _blade):
			if _grid.kind[cell] == DishGrid.MYCELIUM and not found.has(cell):
				found.append(cell)
	return found


## Sap a stroke would free, for the bot and the blade preview.
func worth(from: Vector2, to: Vector2, tick: int) -> int:
	var total: int = 0
	for cell: int in cells_under(from, to):
		total += sap_of(cell, tick)
	return total


## Books the sap of the cut cells. Call before they are removed. Returns how many shoots
## break out of the edge now.
func bleed(cells: PackedInt32Array, tick: int) -> int:
	if not is_ready(tick):
		surge = maxf(surge - WOUND * float(cells.size()), 0.0)
		return 0
	if tick - _last_cut > STROKE_TICKS:
		sap = 0
	_last_cut = tick
	var starts: bool = surge <= 0.0
	var freed: int = 0
	for cell: int in cells:
		freed += sap_of(cell, tick)
	sap += freed
	total_sap += freed
	@warning_ignore("integer_division")
	var shoots: int = sap / SAP_PER_SHOOT
	sap %= SAP_PER_SHOOT
	if shoots > 0:
		if starts:
			_stroke_until = tick + STROKE_TICKS
		var strength: float = _feed * _length
		surge = minf(surge + SURGE_PER_SHOOT * strength * float(shoots), MAX_SURGE * strength)
	return shoots


## A cell of the growing edge (x) and the bare cell next to it (y). x is -1 when a few
## tries find none.
func find_edge(front: CellQueue) -> Vector2i:
	for attempt: int in 16:
		var cell: int = front.pop()
		if cell < 0:
			break
		front.push(cell)
		if _grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		for offset: int in DishGrid.NEIGHBORS:
			if _grid.kind[cell + offset] == DishGrid.EMPTY:
				return Vector2i(cell, cell + offset)
	return Vector2i(-1, -1)
