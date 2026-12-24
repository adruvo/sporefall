class_name StandSchool
extends StandAssault
## The last stand of the bioreactor: swimmers come as a school, side by side, and mow a lane
## through the mat that stays bare for a while. One swipe along the line kills them all. The
## pump turns with every school, so each comes round from the other side.

const LEAST: int = 4
const MORE: int = 4
const GAP: float = 5.6
## Cells the school swims per tick, and ticks until it has had enough.
const PACE: float = 0.78
const GRAZE: float = 3.6
const BARREN_TICKS: int = 120
## The school turns this much toward the middle on its way round.
const RING: float = 50.0
const FOOD: float = 6.0
const CRASH_REACH: float = 14.0
## Ticks in the dish after which a school has eaten its fill: that is a blow that landed.
const MEAL_TICKS: int = 84
## By step of fury: share of the pace more, schools more at once from all around, ticks less for
## their meal and between two waves.
const HOT_PACE: float = 0.3
const HOT_SCHOOLS: float = 0.5
const HOT_MEAL: float = 15.0
const HOT_PAUSE: float = 18.0

## Every school as the middle of its line, its direction and which of its swimmers live.
var schools: Array[School] = []
var ground: BarrenGround = BarrenGround.new()


class School:
	var at: Vector2 = Vector2.ZERO
	var dir: float = 0.0
	var spin: float = 1.0
	var alive: PackedByteArray = PackedByteArray()
	var size: int = 0
	var ticks: int = 0
	var fed: bool = false

	func place(index: int) -> Vector2:
		var side: Vector2 = Vector2.RIGHT.rotated(dir + PI * 0.5)
		var off: float = float(index) - float(alive.size() - 1) * 0.5
		var behind: Vector2 = Vector2.RIGHT.rotated(dir) * -absf(off) * 1.3
		return at + side * off * GAP + behind

	## The two swimmers that are farthest apart.
	func line() -> PackedVector2Array:
		var first: int = alive.find(1)
		if first < 0:
			return PackedVector2Array()
		var over: Vector2 = Vector2.RIGHT.rotated(dir + PI * 0.5) * 2.5
		return PackedVector2Array([place(first) - over, place(alive.rfind(1)) + over])


func stroke() -> PackedVector2Array:
	for school: School in schools:
		if school.at.distance_to(Vector2(DishGrid.CENTER, DishGrid.CENTER)) < DishGrid.RADIUS:
			return school.line()
	return PackedVector2Array()


func slash(sim: DishSim, from: Vector2, to: Vector2) -> void:
	var reach: float = StreamField.HIT_RADIUS * sim.params.blade
	for index: int in range(schools.size() - 1, -1, -1):
		var school: School = schools[index]
		for swimmer: int in school.alive.size():
			if school.alive[swimmer] == 0:
				continue
			var spot: Vector2 = school.place(swimmer)
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(spot, from, to)
			if spot.distance_to(nearest) > reach:
				continue
			school.alive[swimmer] = 0
			school.size -= 1
			sim.hazards.stream.kills += 1
			sim.biomass += FOOD
			sim.gain_energy(4.0)
			sim.events.add(SimEvents.Kind.SWIMMER_DEAD, spot.x, spot.y, FOOD)
			sim.hazards.throw_barbs(sim, spot)
		if school.size == 0:
			_parry(sim, school.at, 16.0, float(school.ticks) / float(MEAL_TICKS))
			schools.remove_at(index)


func blast(sim: DishSim, x: float, y: float) -> int:
	var spot: Vector2 = Vector2(x, y)
	slash(sim, spot, spot)
	return 0


## A heavy spore comes down in the middle of a school and leaves few of it.
func crash(sim: DishSim, at: Vector2) -> int:
	var before: int = sim.hazards.stream.kills
	for school: School in schools.duplicate():
		if school.at.distance_to(at) <= CRASH_REACH:
			var line: PackedVector2Array = school.line()
			slash(sim, line[0], line[1])
	return mini(sim.hazards.stream.kills - before, 1)


func heavy_spots(_sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for school: School in schools:
		if DishGrid.inside_dish(school.at.x, school.at.y):
			spots.append(school.at)
	return spots


func _prepare(sim: DishSim) -> void:
	sim.hazards.stream.keep_out()


func _blows() -> float:
	return 0.45


func _pause() -> int:
	return 118 - int(HOT_PAUSE * _heat())


func _send_wave(sim: DishSim) -> void:
	var stream: StreamField = sim.hazards.stream
	stream.turn_pump()
	var side: float = PI if waves % 2 == 0 else 0.0
	_send_school(sim, stream.inlet + side)
	var more: int = int(HOT_SCHOOLS * _heat() + 0.4)
	for index: int in more:
		_send_school(sim, stream.inlet + side + TAU * float(index + 1) / float(more + 1))


func _send_school(sim: DishSim, turn: float) -> void:
	var school: School = School.new()
	school.spin = sim.hazards.stream.spin
	school.size = LEAST + roundi(float(MORE) * force)
	school.alive.resize(school.size)
	school.alive.fill(1)
	school.at = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	school.at += Vector2.RIGHT.rotated(turn) * (DishGrid.RADIUS + 8.0)
	school.dir = turn + PI
	schools.append(school)
	_announce(sim, school.at, 12.0)


func _advance(sim: DishSim) -> void:
	ground.step(sim)
	for index: int in schools.size():
		var school: School = schools[index]
		_swim(sim, school)
		school.ticks += 1
		if not school.fed and school.ticks >= MEAL_TICKS - int(HOT_MEAL * _heat()):
			school.fed = true
			_land(sim, school.at, 14.0)


## Straight in from the rim, then round the middle with the stream, slowly winding.
func _swim(sim: DishSim, school: School) -> void:
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var out: Vector2 = school.at - middle
	var along: Vector2 = out.normalized().orthogonal() * -school.spin
	var home: float = clampf((out.length() - RING) / 26.0, -1.0, 1.0)
	var wanted: float = (along * (1.0 - absf(home) * 0.7) - out.normalized() * home).angle()
	school.dir += clampf(angle_difference(school.dir, wanted), -0.045, 0.045)
	school.at += Vector2.RIGHT.rotated(school.dir) * PACE * (1.0 + HOT_PACE * _heat())
	var keep: float = 1.0 - sim.params.graze_share
	for swimmer: int in school.alive.size():
		if school.alive[swimmer] == 0 or (sim.ticks + swimmer) % 3 != 0:
			continue
		var spot: Vector2 = school.place(swimmer)
		var cells: PackedInt32Array = sim.grid.cells_in_circle(spot.x, spot.y, GRAZE)
		var gone: int = ground.scorch(sim, cells, BARREN_TICKS, minf(keep, 0.75) * 0.5, _rng)
		if gone > 0 and (sim.ticks + swimmer * 5) % 24 == 0:
			sim.events.add(SimEvents.Kind.GRAZE, spot.x, spot.y, float(gone))
