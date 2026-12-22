class_name DieBack
extends RefCounted
## What the last stand does to the mat of every dish: poison is poured on it. Holes break open
## and eat outward, about as fast as a mat grows that is led. Whoever lets go loses ground.

## Ticks between two new holes, and how large one starts.
const HOLE_TICKS: int = 24
const HOLE_RADIUS: float = 2.6
## Chance that a dying cell passes the poison on, for each of its four sides.
const SPREAD: float = 0.62
const SIDES: PackedInt32Array = [-1, 1, -DishGrid.SIZE, DishGrid.SIZE]
const TRIES: int = 8

## Cells that die per tick, 0 while there is no poison.
var rate: float = 0.0
var cells_lost: int = 0

var _budget: float = 0.0
var _edge: CellQueue = CellQueue.new(DishGrid.CELLS)
var _rng: SimRng


func _init(rng: SimRng) -> void:
	_rng = rng


func step(sim: DishSim) -> void:
	if rate <= 0.0:
		return
	if sim.ticks % HOLE_TICKS == 0:
		_open_hole(sim)
	_budget = minf(_budget + rate, rate * 4.0)
	var pops: int = int(_budget) * 3
	while _budget >= 1.0 and _edge.count > 0 and pops > 0:
		pops -= 1
		var cell: int = _edge.pop()
		if sim.grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		_budget -= 1.0
		cells_lost += 1
		sim.lose_cell(cell)
		for side: int in SIDES:
			if sim.grid.kind[cell + side] == DishGrid.MYCELIUM and _rng.chance(SPREAD):
				_edge.push(cell + side)


func _open_hole(sim: DishSim) -> void:
	for attempt: int in TRIES:
		var out: Vector2 = Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU))
		out *= sqrt(_rng.next_float()) * (DishGrid.RADIUS - 6.0)
		var at: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER) + out
		if sim.grid.kind[DishGrid.index_of(at.x, at.y)] != DishGrid.MYCELIUM:
			continue
		for cell: int in sim.grid.cells_in_circle(at.x, at.y, HOLE_RADIUS):
			_edge.push(cell)
		sim.events.add(SimEvents.Kind.HOLE, at.x, at.y, 0.0, HOLE_RADIUS)
		return
