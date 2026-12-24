class_name ThreatPools
extends RefCounted
## Where danger is in the dish right now, as pools in which the mat gives up its light, so that
## a strain, a mark or a glacier leads the eye on a dish that is full of growth. A pool comes
## and goes softly and glides along with its threat. Reads the sim, never changes it.

const MOST: int = 12
## Share of its strength that a pool gains or loses in a second.
const PACE: float = 3.2
## A threat this close to where one was, in cells, is the same one.
const SAME: float = 12.0
## Dark ground around a threat, in cells, on top of its own size.
const ROOM: float = 4.0

var _at: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _power: PackedFloat32Array = PackedFloat32Array()


func reset() -> void:
	_at.clear()
	_reach.clear()
	_power.clear()


func count() -> int:
	return _at.size()


## Everything that threatens the colony, as spot and radius in cells, the most urgent first.
static func threats_of(sim: DishSim) -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	if sim.phase != DishSim.Phase.RUNNING:
		return all
	if sim.stand.is_active():
		_add_stand(sim, all)
	if sim.hazards.drops.is_marked():
		all.append(_spot(sim.hazards.drops.mark_at, StrainDrops.MARK_RADIUS))
	if sim.hazards.virus.mark_tick >= 0:
		all.append(_spot(sim.hazards.virus.mark_at, StandPlague.REACH))
	if sim.chamber.flash_tick >= 0:
		all.append(_spot(sim.chamber.flash_at, UvChamber.FLASH_RADIUS))
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if sim.threats.is_colony_alive(colony):
			var size: float = sqrt(float(sim.threats.colony_cells(colony)) / PI)
			all.append(_spot(sim.threats.core_position(colony), maxf(size, 6.0)))
	var stream: StreamField = sim.hazards.stream
	for index: int in stream.swimmer_back.size():
		if stream.swimmer_back[index] == 0:
			all.append(Vector3(stream.swimmer_x[index], stream.swimmer_y[index], 4.0))
	return all


static func _add_stand(sim: DishSim, all: PackedVector3Array) -> void:
	var assault: StandAssault = sim.stand.assault
	if assault is StandSchool:
		for school: StandSchool.School in (assault as StandSchool).schools:
			all.append(_spot(school.at, 13.0))
		return
	var reach: float = StandFlashes.REACH
	if assault is StandGlaciers:
		reach = StandGlaciers.HALF_WIDTH * 0.8
	for mark: Vector3 in assault.warnings(sim):
		all.append(Vector3(mark.x, mark.y, reach))


static func _spot(at: Vector2, reach: float) -> Vector3:
	return Vector3(at.x, at.y, reach)


## The pools after delta seconds: x, y and radius in dish radii, w is the strength.
func update(sim: DishSim, delta: float) -> PackedVector4Array:
	var wanted: PackedByteArray = PackedByteArray()
	wanted.resize(_at.size())
	for threat: Vector3 in threats_of(sim):
		var spot: Vector2 = Vector2(threat.x, threat.y)
		var known: int = _find(spot, wanted)
		if known >= 0:
			wanted[known] = 1
			_at[known] = spot
			_reach[known] = move_toward(_reach[known], threat.z + ROOM, delta * 40.0)
		elif _at.size() < MOST:
			_at.append(spot)
			_reach.append(threat.z + ROOM)
			_power.append(0.0)
			wanted.append(1)
	var pools: PackedVector4Array = PackedVector4Array()
	for index: int in range(_at.size() - 1, -1, -1):
		var goal: float = float(wanted[index])
		_power[index] = move_toward(_power[index], goal, delta * PACE)
		if _power[index] <= 0.0 and goal <= 0.0:
			_at.remove_at(index)
			_reach.remove_at(index)
			_power.remove_at(index)
			continue
		var place: Vector2 = _at[index] / DishGrid.CENTER - Vector2.ONE
		var radius: float = _reach[index] / DishGrid.CENTER
		pools.append(Vector4(place.x, place.y, radius, _power[index]))
	return pools


## The pool that follows a threat, -1 for none. taken marks those that are given away.
func _find(spot: Vector2, taken: PackedByteArray) -> int:
	var best: float = SAME
	var found: int = -1
	for index: int in _at.size():
		var apart: float = _at[index].distance_to(spot)
		if taken[index] == 0 and apart <= best:
			best = apart
			found = index
	return found
