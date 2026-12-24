class_name StandPlague
extends StandAssault
## The last stand of the blood agar: two needles at once with a strain that runs several times
## as fast, knows no memory and hardly weakens. A burst on a mark stops the needle. Once it is
## in, only a burst on the sick patch or a cut around it saves the rest.

const WARNING: int = 72
## Ticks between the two needles of one wave.
const STEP: int = 26
const MOST: int = 2
const REACH: float = 8.0
const STRENGTH: int = 70
## Share of the usual time that this strain needs for a step.
const HASTE: float = 0.36
## Needles more in a wave, ticks less of warning and between two needles, by step of fury.
const HOT_NEEDLES: float = 0.7
const HOT_WARNING: float = 12.0
const HOT_STEP: float = 4.0

var spots: PackedVector2Array = PackedVector2Array()
var due: PackedInt32Array = PackedInt32Array()
var warning: int = WARNING
## Where the last needles went in, for the hand that comes too late.
var wounds: PackedVector2Array = PackedVector2Array()


func warnings(sim: DishSim) -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for index: int in spots.size():
		var share: float = 1.0 - float(due[index] - sim.ticks) / float(warning)
		all.append(Vector3(spots[index].x, spots[index].y, clampf(share, 0.0, 1.0)))
	return all


func burst_spots(sim: DishSim) -> PackedVector2Array:
	var all: PackedVector2Array = spots.duplicate()
	for wound: Vector2 in wounds:
		if sim.hazards.virus.is_sick(DishGrid.index_of(wound.x, wound.y)):
			all.append(wound)
	return all


func blast(sim: DishSim, x: float, y: float) -> int:
	var reach: float = sim.params.burst_radius + REACH
	for index: int in spots.size():
		if spots[index].distance_to(Vector2(x, y)) > reach:
			continue
		_parry(sim, spots[index], REACH, _late(sim, due[index], warning))
		spots.remove_at(index)
		due.remove_at(index)
		sim.hazards.virus.cures += 1
		return DishHazards.CURE_SPORES
	return 0


func _prepare(sim: DishSim) -> void:
	sim.hazards.virus.run_wild(HASTE)


func _blows() -> float:
	return 1.4


func _pause() -> int:
	return 116


func _send_wave(sim: DishSim) -> void:
	warning = WARNING - int(HOT_WARNING * _heat())
	var step_ticks: int = STEP - int(HOT_STEP * _heat())
	for index: int in _count(MOST) + int(HOT_NEEDLES * _heat()):
		var spot: Vector2 = _spot_on_mat(sim, 62.0, spots, 44.0)
		if spot == Vector2.ZERO:
			continue
		spots.append(spot)
		due.append(sim.ticks + warning + step_ticks * index)
		_announce(sim, spot, REACH)


func _advance(sim: DishSim) -> void:
	for index: int in range(spots.size() - 1, -1, -1):
		if sim.ticks < due[index]:
			continue
		var spot: Vector2 = spots[index]
		spots.remove_at(index)
		due.remove_at(index)
		wounds.append(spot)
		var strength: float = float(STRENGTH) * (0.4 + 0.6 * force) * sim.params.virus_share
		sim.hazards.virus.break_out(spot, int(strength), sim.ticks)
		_land(sim, spot, REACH * 1.6)
