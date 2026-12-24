class_name PowerLines
extends RefCounted
## The last dish hangs on the machines of the lab: lamp, cooling and injector each have a
## socket at the rim. Growth that covers a socket eats through its line, and the machine is
## dead for the rest of the run.

enum Machine { LAMP, COOLING, INJECTOR }

const RING: float = 78.0
const RADIUS: float = 6.5
const CHECK_EVERY: int = 3
## Share of the socket that has to be covered.
const COVER: float = 0.6
## Ticks of cover that cut a line.
const CUT_TICKS: float = 90.0
const LINE_FOOD: float = 90.0
const NEARLY: float = 0.98

var socket_x: PackedFloat32Array = PackedFloat32Array()
var socket_y: PackedFloat32Array = PackedFloat32Array()
## 0 to 1, how far the line is eaten through.
var eaten: PackedFloat32Array = PackedFloat32Array()
var lines_left: int = 0

var _grid: DishGrid
var _params: RunParams
var _events: SimEvents


func _init(
	grid: DishGrid, spec: DishSpec, params: RunParams, rng: SimRng, events: SimEvents
) -> void:
	_grid = grid
	_params = params
	_events = events
	if spec.power_lines <= 0:
		return
	var turn: float = rng.range_float(0.0, TAU)
	for line: int in spec.power_lines:
		var at: float = turn + TAU * float(line) / float(spec.power_lines)
		socket_x.append(DishGrid.CENTER + cos(at) * RING)
		socket_y.append(DishGrid.CENTER + sin(at) * RING)
		eaten.append(0.0)
	lines_left = spec.power_lines


func count() -> int:
	return eaten.size()


func is_cut(line: int) -> bool:
	return eaten[line] >= 1.0


func socket(line: int) -> Vector2:
	return Vector2(socket_x[line], socket_y[line])


## A heavy blow beside a socket eats a share of its line. Returns how many lines it hit. The
## line falls on the next step in which growth covers it.
func gnaw(at: Vector2, reach: float, share: float) -> int:
	var hits: int = 0
	for line: int in eaten.size():
		if not is_cut(line) and socket(line).distance_to(at) <= reach + RADIUS:
			eaten[line] = minf(eaten[line] + share, NEARLY)
			hits += 1
	return hits


## Returns the machine that lost its power on this tick, -1 for none.
func step(tick: int) -> int:
	if lines_left <= 0 or tick % CHECK_EVERY != 0:
		return -1
	for line: int in eaten.size():
		if is_cut(line):
			continue
		var cells: PackedInt32Array = _grid.cells_in_circle(socket_x[line], socket_y[line], RADIUS)
		var held: int = 0
		for cell: int in cells:
			held += 1 if _grid.kind[cell] == DishGrid.MYCELIUM else 0
		if float(held) < float(cells.size()) * COVER:
			eaten[line] = maxf(eaten[line] - 0.01, 0.0)
			continue
		eaten[line] += float(CHECK_EVERY) / CUT_TICKS * _params.line_speed
		if is_cut(line):
			eaten[line] = 1.0
			lines_left -= 1
			_events.add(
				SimEvents.Kind.LINE_CUT, socket_x[line], socket_y[line], LINE_FOOD, float(line)
			)
			return line
	return -1
