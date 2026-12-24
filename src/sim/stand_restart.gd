class_name StandRestart
extends StandAssault
## The last stand of the lab: all machines try to start again, the dead ones too. A socket that
## lights up vents the growth on it and loads. Holding the pull on it lets the colony choke it.
## One that gets its load fires once with everything its machine has.

const LOAD_TICKS: int = 112
## Ticks between the sockets of one wave.
const STEP: int = 34
const MOST: int = 2
## Ticks of pulling that choke a socket, and how near the pull has to be.
const CHOKE_TICKS: float = 26.0
const HOLD_REACH: float = 17.0
const CRASH_CHOKE: float = 0.4
const VENT_RADIUS: float = 11.0
const BARREN_TICKS: int = 140
const FLASHES: int = 4
const FLASH_RADIUS: float = 17.0
const ICE_RADIUS: float = 20.0
const STRENGTH: int = 60
## Share of the load speed that a step of fury adds.
const HOT_LOAD: float = 0.5
## How much longer a furious socket has to be choked, by step of fury.
const HOT_CHOKE: float = 0.12
## Ticks less between two waves, by step of fury.
const HOT_PAUSE: float = 20.0
## The heat at which all three sockets load.
const ALL_FROM: float = 0.9

## 0 to 1 by socket: how far it is loaded and how far it is choked. A charge below 0 waits.
var charge: PackedFloat32Array = PackedFloat32Array()
var choke: PackedFloat32Array = PackedFloat32Array()
var active: PackedByteArray = PackedByteArray()
var ground: BarrenGround = BarrenGround.new()

var _spots: PackedVector2Array = PackedVector2Array()
var _next_socket: int = 0


func warnings(_sim: DishSim) -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for socket: int in _spots.size():
		if active[socket] != 0 and charge[socket] >= 0.0:
			all.append(Vector3(_spots[socket].x, _spots[socket].y, charge[socket]))
	return all


func is_loading(socket: int) -> bool:
	return socket < active.size() and active[socket] != 0 and charge[socket] >= 0.0


## The socket at a spot, -1 for none.
func socket_at(spot: Vector2) -> int:
	return _spots.find(spot)


## The socket that will fire first.
func pull_spot() -> Vector2:
	var best: float = -1.0
	var spot: Vector2 = Vector2.ZERO
	for socket: int in _spots.size():
		if is_loading(socket) and charge[socket] > best:
			best = charge[socket]
			spot = _spots[socket]
	return spot


## A heavy spore on a socket does most of the choking at a blow.
func crash(sim: DishSim, at: Vector2) -> int:
	for socket: int in _spots.size():
		if is_loading(socket) and _spots[socket].distance_to(at) <= HOLD_REACH:
			choke[socket] += CRASH_CHOKE * sim.params.line_speed
			return 1
	return 0


func _prepare(sim: DishSim) -> void:
	sim.hazards.stop_shifts(sim.ticks)
	sim.hazards.virus.run_wild(StandPlague.HASTE)
	for line: int in sim.hazards.lines.count():
		_spots.append(sim.hazards.lines.socket(line))
	charge.resize(_spots.size())
	choke.resize(_spots.size())
	active.resize(_spots.size())
	_next_socket = _rng.range_int(0, maxi(_spots.size() - 1, 0))


func _blows() -> float:
	return 1.9


func _pause() -> int:
	return 122 - int(HOT_PAUSE * _heat())


func _send_wave(sim: DishSim) -> void:
	for index: int in mini(_count(MOST) + int(_heat() >= ALL_FROM), _spots.size()):
		var socket: int = _next_socket
		_next_socket = (_next_socket + 1) % _spots.size()
		if active[socket] != 0:
			continue
		active[socket] = 1
		charge[socket] = -float(STEP * index) / float(LOAD_TICKS)
		choke[socket] = 0.0
		_announce(sim, _spots[socket], VENT_RADIUS)


func _advance(sim: DishSim) -> void:
	ground.step(sim)
	for socket: int in _spots.size():
		if active[socket] == 0:
			continue
		var before: float = charge[socket]
		charge[socket] += (1.0 + HOT_LOAD * _heat()) / float(LOAD_TICKS)
		if before < 0.0 and charge[socket] >= 0.0:
			_vent(sim, _spots[socket])
		if charge[socket] >= 0.0 and sim.pulls_near(_spots[socket], HOLD_REACH):
			var grip: float = sim.params.line_speed / CHOKE_TICKS * 0.6
			choke[socket] += grip / (1.0 + HOT_CHOKE * _heat())
		if choke[socket] >= 1.0:
			active[socket] = 0
			_parry(sim, _spots[socket], VENT_RADIUS, charge[socket])
		elif charge[socket] >= 1.0:
			active[socket] = 0
			_fire(sim, socket)


func _vent(sim: DishSim, spot: Vector2) -> void:
	for cell: int in sim.grid.cells_in_circle(spot.x, spot.y, VENT_RADIUS):
		if sim.grid.kind[cell] == DishGrid.MYCELIUM:
			sim.lose_cell(cell)


func _fire(sim: DishSim, socket: int) -> void:
	_land(sim, _spots[socket], VENT_RADIUS * 2.0)
	var others: PackedVector2Array = PackedVector2Array()
	for blow: int in FLASHES:
		var spot: Vector2 = _spot_on_mat(sim, 74.0, others, FLASH_RADIUS * 1.5)
		if spot == Vector2.ZERO:
			continue
		others.append(spot)
		match socket:
			PowerLines.Machine.LAMP:
				var burnt: PackedInt32Array = sim.grid.cells_in_circle(spot.x, spot.y, FLASH_RADIUS)
				ground.scorch(sim, burnt, BARREN_TICKS, sim.params.uv_resist * 0.45, _rng)
				sim.events.add(SimEvents.Kind.FLASH, spot.x, spot.y, 0.0, FLASH_RADIUS)
			PowerLines.Machine.COOLING:
				for cell: int in sim.grid.cells_in_circle(spot.x, spot.y, ICE_RADIUS * 0.9):
					sim.hazards.frost.bury(cell)
			_:
				var strength: int = int(float(STRENGTH) * sim.params.virus_share)
				sim.hazards.virus.break_out(spot, strength, sim.ticks)
