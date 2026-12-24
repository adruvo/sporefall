class_name StandGlaciers
extends StandAssault
## The last stand of the cold room: glaciers push in from the rim toward the middle and bury
## the mat. A burst beside the head of one breaks it all the way back to the rim. What one that
## got through has buried stays ice.

const MOST: int = 2
## Glaciers on the dish at the same time.
const CROWD: int = 6
## Cells the head moves per tick, and where it stops.
const PACE: float = 0.7
## Ticks a glacier that got through rests before it is only ice, and makes room for a new one.
const REST: int = 110
const INNER: float = 12.0
const HALF_WIDTH: float = 17.0
## Reach of a burst against a head, on top of its radius.
const HEAD_REACH: float = 13.0
## Glaciers more in a wave and share of the pace more, by step of fury.
const HOT_HEADS: float = 1.0
const HOT_PACE: float = 0.3

## Angle of every glacier and how far its head is from the middle.
var angles: PackedFloat32Array = PackedFloat32Array()
var heads: PackedFloat32Array = PackedFloat32Array()

var _rested: PackedInt32Array = PackedInt32Array()


func head(index: int) -> Vector2:
	var out: Vector2 = Vector2.RIGHT.rotated(angles[index])
	return Vector2(DishGrid.CENTER, DishGrid.CENTER) + out * heads[index]


func warnings(_sim: DishSim) -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for index: int in angles.size():
		var at: Vector2 = head(index)
		var share: float = (DishGrid.RADIUS - heads[index]) / (DishGrid.RADIUS - INNER)
		all.append(Vector3(at.x, at.y, clampf(share, 0.0, 1.0)))
	return all


## The mat right in front of a head, then the mat at its sides.
func burst_spots(sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for index: int in angles.size():
		if heads[index] > DishGrid.RADIUS - 12.0:
			continue
		var inward: Vector2 = -Vector2.RIGHT.rotated(angles[index])
		for turn: float in [0.0, 1.1, -1.1, 1.8, -1.8]:
			var spot: Vector2 = head(index) + inward.rotated(turn) * (HEAD_REACH + 1.0)
			if DishGrid.inside_dish(spot.x, spot.y) and sim.can_burst(spot.x, spot.y):
				spots.append(spot)
				break
	return spots


func blast(sim: DishSim, x: float, y: float) -> int:
	var extra: int = 0
	var reach: float = (HEAD_REACH + sim.params.burst_radius) * (0.8 + 0.2 * sim.params.shatter)
	for index: int in range(angles.size() - 1, -1, -1):
		var at: Vector2 = head(index)
		if at.distance_to(Vector2(x, y)) > reach:
			continue
		var late: float = (DishGrid.RADIUS - heads[index]) / (DishGrid.RADIUS - INNER)
		_break(sim, index)
		_parry(sim, at, HALF_WIDTH, late)
		extra += 3
	return extra


func _prepare(sim: DishSim) -> void:
	sim.hazards.frost.glaciers = true


func _blows() -> float:
	return 1.3


func _pause() -> int:
	return 96


func _send_wave(sim: DishSim) -> void:
	for index: int in _count(MOST) + int(HOT_HEADS * _heat()):
		if angles.size() >= CROWD:
			return
		for attempt: int in 16:
			var angle: float = _rng.range_float(0.0, TAU)
			var free: bool = true
			for other: float in angles:
				free = free and absf(angle_difference(angle, other)) > 0.62
			if not free:
				continue
			angles.append(angle)
			heads.append(DishGrid.RADIUS)
			_rested.append(0)
			var at: Vector2 = head(angles.size() - 1)
			_announce(sim, at, HALF_WIDTH)
			break


func _advance(sim: DishSim) -> void:
	for index: int in range(angles.size() - 1, -1, -1):
		if heads[index] <= INNER:
			_rested[index] += 1
			if _rested[index] > REST:
				_forget(index)
			continue
		var before: float = heads[index]
		heads[index] = maxf(before - PACE * (1.0 + HOT_PACE * _heat()), INNER)
		_freeze_front(sim, index, before)
		if heads[index] <= INNER:
			_land(sim, head(index), HALF_WIDTH)


## Ice covers the strip between the old and the new place of the head: a round tongue.
func _freeze_front(sim: DishSim, index: int, before: float) -> void:
	var out: Vector2 = Vector2.RIGHT.rotated(angles[index])
	var side: Vector2 = out.orthogonal()
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var steps: int = int(HALF_WIDTH * 2.6)
	for step_index: int in steps + 1:
		var across: float = lerpf(-1.0, 1.0, float(step_index) / float(steps))
		# The edges lag behind the middle and are ragged.
		var lag: float = across * across * 11.0 + _rng.range_float(0.0, 2.2)
		for depth: int in 2:
			var spot: Vector2 = middle + out * (before + lag - 0.7 * float(depth))
			spot += side * across * HALF_WIDTH
			if DishGrid.inside_dish(spot.x, spot.y):
				sim.hazards.frost.bury(DishGrid.index_of(spot.x, spot.y))


func _break(sim: DishSim, index: int) -> void:
	var out: Vector2 = Vector2.RIGHT.rotated(angles[index])
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var from: float = heads[index]
	_forget(index)
	var along: float = from
	while along < DishGrid.RADIUS + 6.0:
		var spot: Vector2 = middle + out * along
		sim.hazards.frost.shatter(spot.x, spot.y, HALF_WIDTH + 3.0, sim.mat.front, false)
		along += HALF_WIDTH


func _forget(index: int) -> void:
	angles.remove_at(index)
	heads.remove_at(index)
	_rested.remove_at(index)
