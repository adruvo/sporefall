class_name StandFlashes
extends StandAssault
## The last stand of the UV chamber: a storm of flashes. The marks come in groups and go off
## one after another. A burst inside a mark throws the patch out in time. A flash that lands
## scorches a wide hole in which nothing grows for a while.

const WARNING: int = 74
## Ticks between the flashes of one group.
const STEP: int = 20
const MOST: int = 3
const REACH: float = 12.0
const BLAST: float = 19.0
const BARREN_TICKS: int = 150
## Marks more in a group, and ticks less of warning and between two flashes, by step of fury.
const HOT_MARKS: float = 1.0
const HOT_WARNING: float = 12.0
const HOT_STEP: float = 3.0

var spots: PackedVector2Array = PackedVector2Array()
var due: PackedInt32Array = PackedInt32Array()
var warning: int = WARNING
var ground: BarrenGround = BarrenGround.new()


func warnings(sim: DishSim) -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for index: int in spots.size():
		var share: float = 1.0 - float(due[index] - sim.ticks) / float(warning)
		all.append(Vector3(spots[index].x, spots[index].y, clampf(share, 0.0, 1.0)))
	return all


func burst_spots(_sim: DishSim) -> PackedVector2Array:
	return spots


func blast(sim: DishSim, x: float, y: float) -> int:
	for index: int in spots.size():
		if spots[index].distance_to(Vector2(x, y)) > REACH:
			continue
		_parry(sim, spots[index], REACH, _late(sim, due[index], warning))
		spots.remove_at(index)
		due.remove_at(index)
		return UvChamber.ESCAPE_SPORES
	return 0


func _prepare(sim: DishSim) -> void:
	sim.chamber.storm = true


func _blows() -> float:
	return 1.3


func _pause() -> int:
	return 112


func _send_wave(sim: DishSim) -> void:
	warning = WARNING - int(HOT_WARNING * _heat())
	var step_ticks: int = STEP - int(HOT_STEP * _heat())
	for index: int in _count(MOST) + int(HOT_MARKS * _heat()):
		var spot: Vector2 = _spot_on_mat(sim, 74.0, spots, BLAST * 1.9)
		if spot == Vector2.ZERO:
			continue
		spots.append(spot)
		due.append(sim.ticks + warning + step_ticks * index)
		_announce(sim, spot, REACH)


func _advance(sim: DishSim) -> void:
	ground.step(sim)
	for index: int in range(spots.size() - 1, -1, -1):
		if sim.ticks < due[index]:
			continue
		var spot: Vector2 = spots[index]
		spots.remove_at(index)
		due.remove_at(index)
		var cells: PackedInt32Array = sim.grid.cells_in_circle(spot.x, spot.y, BLAST)
		ground.scorch(sim, cells, BARREN_TICKS, sim.params.uv_resist * 0.45, _rng)
		_land(sim, spot, BLAST)
