class_name StreamField
extends RefCounted
## The bioreactor. The medium turns around the middle, fastest halfway to the rim, and takes
## tips, spores and food along. Swimmers ride it, settle on the colony and graze holes into
## it until a swipe, a burst or a landing spore hits them.

## Ticks between two moves of the drifting food, and cells of the grid it is stamped into.
const DRIFT_EVERY: int = 3
const GRAZE_RADIUS: float = 2.4
const HIT_RADIUS: float = 4.2
const RETARGET_TICKS: int = 25
const SWIM_SPEED: float = 0.42
const SWIMMER_FOOD: float = 6.0
## Swimmers on top of the usual ones in the swarm of the last stand.
const SWARM_EXTRA: int = 4
## Where new food and new swimmers come in.
const INLET_RING: float = 80.0
## Share of the stream a spore in flight gives in to.
const SPORE_DRIFT: float = 0.55

var spin: float = 1.0
## Eases toward spin when the pump turns around.
var flow: float = 1.0
var inlet: float = 0.0
## Grows with the share of the dish that is taken, 1 at the start.
var pressure: float = 1.0

var swimmer_x: PackedFloat32Array = PackedFloat32Array()
var swimmer_y: PackedFloat32Array = PackedFloat32Array()
var swimmer_dir: PackedFloat32Array = PackedFloat32Array()
## Tick on which a dead swimmer is replaced, 0 while it lives.
var swimmer_back: PackedInt32Array = PackedInt32Array()
## Swimmers killed in the run.
var kills: int = 0

var _grid: DishGrid
var _spec: DishSpec
var _params: RunParams
var _content: DishContent
var _rng: SimRng
var _events: SimEvents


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
	if not is_active():
		return
	spin = 1.0 if rng.chance(0.5) else -1.0
	flow = spin
	inlet = rng.range_float(0.0, TAU)
	for index: int in spec.swimmers:
		swimmer_x.append(0.0)
		swimmer_y.append(0.0)
		swimmer_dir.append(0.0)
		# They arrive one after another, not as a swarm at the first second.
		swimmer_back.append(150 + 90 * index)


func is_active() -> bool:
	return _spec.stream > 0.0


## Movement of the medium at a point, in cells per tick.
func at(x: float, y: float) -> Vector2:
	if not is_active():
		return Vector2.ZERO
	var dx: float = x - DishGrid.CENTER
	var dy: float = y - DishGrid.CENTER
	var reach: float = sqrt(dx * dx + dy * dy)
	if reach < 1.0:
		return Vector2.ZERO
	var speed: float = _spec.stream * flow * sin(PI * minf(reach / DishGrid.RADIUS, 1.0))
	return Vector2(-dy, dx) / reach * speed


## Where a spore that aims at a point really lands.
func carry(from: Vector2, to: Vector2) -> Vector2:
	if not is_active():
		return to
	var ticks: float = 10.0 + from.distance_to(to) * 0.35
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var out: Vector2 = to - middle
	var push: float = at((from.x + to.x) * 0.5, (from.y + to.y) * 0.5).length() * signf(flow)
	return middle + out.rotated(push * ticks * SPORE_DRIFT / maxf(out.length(), 12.0))


## The last stand: the pump turns, and every swimmer there is comes in one swarm.
func swarm(tick: int) -> void:
	if not is_active():
		return
	spin = -spin
	_events.add(SimEvents.Kind.PUMP, DishGrid.CENTER, DishGrid.CENTER, spin)
	for extra: int in SWARM_EXTRA:
		swimmer_x.append(0.0)
		swimmer_y.append(0.0)
		swimmer_dir.append(0.0)
		swimmer_back.append(tick + 1)
	var wait: int = 0
	for index: int in swimmer_back.size():
		if swimmer_back[index] != 0:
			wait += 1
			swimmer_back[index] = tick + 9 * wait


func swimmers_alive() -> int:
	var total: int = 0
	for back: int in swimmer_back:
		total += 1 if back == 0 else 0
	return total


func step(tick: int, front: CellQueue) -> void:
	if not is_active():
		return
	if _spec.pump_period > 0 and tick % _spec.pump_period == 0:
		spin = -spin
		_events.add(SimEvents.Kind.PUMP, DishGrid.CENTER, DishGrid.CENTER, spin)
	flow = move_toward(flow, spin, 0.05)
	_step_swimmers(tick, front)


## Moves the food a little further round. Returns the nodes that now touch the colony, as
## pairs of node and cell.
func drift(tick: int, alive: PackedByteArray) -> PackedInt32Array:
	var caught: PackedInt32Array = PackedInt32Array()
	if not is_active() or tick % DRIFT_EVERY != 0:
		return caught
	for node: int in alive.size():
		if alive[node] == 0:
			continue
		var x: float = _content.node_x[node]
		var y: float = _content.node_y[node]
		var move: Vector2 = at(x, y) * float(DRIFT_EVERY)
		var spot: Vector2 = Vector2(x + move.x, y + move.y)
		# A turn along the tangent would creep outward, so the ring is kept.
		var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		var ring: float = middle.distance_to(Vector2(x, y))
		spot = middle + (spot - middle).normalized() * ring
		_lift(node)
		_content.node_x[node] = spot.x
		_content.node_y[node] = spot.y
		var touched: int = _set_down(node)
		if touched >= 0:
			caught.append(node)
			caught.append(touched)
	return caught


## New food at the inlet, in the place of an eaten node. Returns the node, -1 without one.
func feed(tick: int, alive: PackedByteArray) -> int:
	if not is_active() or _spec.feed_period <= 0 or tick % _spec.feed_period != 0:
		return -1
	for node: int in alive.size():
		if alive[node] != 0 or _content.node_value[node] >= DishLayout.LARGE_VALUE:
			continue
		var ring: float = _rng.range_float(0.45, 0.95) * INLET_RING
		_content.node_x[node] = DishGrid.CENTER + cos(inlet) * ring
		_content.node_y[node] = DishGrid.CENTER + sin(inlet) * ring
		_set_down(node)
		_events.add(SimEvents.Kind.FEED, _content.node_x[node], _content.node_y[node])
		return node
	return -1


## Kills every swimmer near a line. Returns where they were.
func strike(from: Vector2, to: Vector2, reach: float, tick: int) -> PackedVector2Array:
	var hit: PackedVector2Array = PackedVector2Array()
	for index: int in swimmer_back.size():
		if swimmer_back[index] != 0:
			continue
		var spot: Vector2 = Vector2(swimmer_x[index], swimmer_y[index])
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(spot, from, to)
		if spot.distance_to(nearest) > reach:
			continue
		swimmer_back[index] = tick + int(float(_spec.swimmer_rest) / pressure)
		kills += 1
		hit.append(spot)
		_events.add(SimEvents.Kind.SWIMMER_DEAD, spot.x, spot.y, SWIMMER_FOOD)
	return hit


func _lift(node: int) -> void:
	var reach: float = _content.node_radius[node] + _params.catch_reach
	for cell: int in _grid.cells_in_circle(_content.node_x[node], _content.node_y[node], reach):
		if _grid.node_at[cell] == node + 1:
			_grid.node_at[cell] = 0


## Stamps a node where it is now. Returns a mycelium cell under it, -1 on bare agar.
func _set_down(node: int) -> int:
	var touched: int = -1
	var reach: float = _content.node_radius[node] + _params.catch_reach
	for cell: int in _grid.cells_in_circle(_content.node_x[node], _content.node_y[node], reach):
		if _grid.node_at[cell] == 0:
			_grid.node_at[cell] = node + 1
		if _grid.kind[cell] == DishGrid.MYCELIUM:
			touched = cell
	return touched


func _step_swimmers(tick: int, front: CellQueue) -> void:
	for index: int in swimmer_back.size():
		if swimmer_back[index] != 0:
			if tick >= swimmer_back[index]:
				_enter(index)
			continue
		var x: float = swimmer_x[index]
		var y: float = swimmer_y[index]
		if _grid.kind[DishGrid.index_of(x, y)] == DishGrid.MYCELIUM:
			_graze(index, tick, front)
			continue
		if (tick + index * 7) % RETARGET_TICKS == 0:
			swimmer_dir[index] = _scent(x, y, swimmer_dir[index])
		var push: Vector2 = at(x, y) * 0.6
		x += push.x + cos(swimmer_dir[index]) * SWIM_SPEED
		y += push.y + sin(swimmer_dir[index]) * SWIM_SPEED
		if not DishGrid.inside_dish(x, y):
			swimmer_dir[index] = atan2(DishGrid.CENTER - y, DishGrid.CENTER - x)
			continue
		swimmer_x[index] = x
		swimmer_y[index] = y


func _enter(index: int) -> void:
	swimmer_back[index] = 0
	swimmer_x[index] = DishGrid.CENTER + cos(inlet) * INLET_RING
	swimmer_y[index] = DishGrid.CENTER + sin(inlet) * INLET_RING
	swimmer_dir[index] = inlet + PI
	_events.add(SimEvents.Kind.SWIMMER_IN, swimmer_x[index], swimmer_y[index])


## Eats the mat below and creeps on into it.
func _graze(index: int, tick: int, front: CellQueue) -> void:
	var x: float = swimmer_x[index]
	var y: float = swimmer_y[index]
	if not _rng.chance(minf(_spec.swimmer_bite * pressure, 1.0) * _params.graze_share):
		return
	var eaten: int = 0
	for cell: int in _grid.cells_in_circle(x, y, GRAZE_RADIUS):
		if _grid.kind[cell] == DishGrid.MYCELIUM:
			_grid.clear(cell)
			eaten += 1
			for offset: int in DishGrid.NEIGHBORS:
				if _grid.kind[cell + offset] == DishGrid.MYCELIUM:
					front.push(cell + offset)
	if tick % 4 == 0:
		_events.add(SimEvents.Kind.GRAZE, x, y, float(eaten))
	swimmer_dir[index] = _scent(x, y, swimmer_dir[index])
	var next: Vector2 = Vector2(x, y) + Vector2.RIGHT.rotated(swimmer_dir[index]) * GRAZE_RADIUS
	if DishGrid.inside_dish(next.x, next.y):
		swimmer_x[index] = next.x
		swimmer_y[index] = next.y


## Direction of the nearest of a few random spots that hold mycelium.
func _scent(x: float, y: float, fallback: float) -> float:
	var best: float = INF
	var dir: float = fallback
	for attempt: int in 6:
		var turn: float = _rng.range_float(0.0, TAU)
		var reach: float = _rng.range_float(3.0, 46.0)
		var spot: Vector2 = Vector2(x + cos(turn) * reach, y + sin(turn) * reach)
		if reach < best and DishGrid.inside_dish(spot.x, spot.y):
			if _grid.kind[DishGrid.index_of(spot.x, spot.y)] == DishGrid.MYCELIUM:
				best = reach
				dir = turn
	return dir
