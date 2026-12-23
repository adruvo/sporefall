class_name StandAssault
extends RefCounted
## What a dish throws at a colony that has as good as taken it. Every dish has an assault of its
## own, built from the hazard the player has learned there, and each is answered by one verb.
## This is what they share: blows that are announced, land or are answered, a clock for the
## waves and what the view, the hints and the bot may ask. LastStand steps it.

## Ticks from the start of the stand to the first wave.
const FIRST_WAVE: int = 18
## Biomass for a blow that was answered in time.
const PARRY_FOOD: float = 14.0

## 1 for the longest stand, less for a colony that got here late.
var force: float = 0.0
var waves: int = 0
## Blows that were answered in time and blows that landed.
var parried: int = 0
var landed: int = 0

var _rng: SimRng
var _next_wave: int = 0


static func for_dish(dish: int, rng: SimRng) -> StandAssault:
	var assault: StandAssault
	match dish:
		DishDefs.DISH_AGAR:
			assault = StandQueen.new()
		DishDefs.DISH_UV:
			assault = StandFlashes.new()
		DishDefs.DISH_COLD:
			assault = StandGlaciers.new()
		DishDefs.DISH_REACTOR:
			assault = StandSchool.new()
		DishDefs.DISH_BLOOD:
			assault = StandPlague.new()
		_:
			assault = StandRestart.new()
	assault._rng = rng
	return assault


func begin(sim: DishSim, strength: float) -> void:
	force = strength
	_next_wave = sim.ticks + FIRST_WAVE
	_prepare(sim)


func step(sim: DishSim) -> void:
	if sim.ticks >= _next_wave:
		_next_wave = sim.ticks + _pause()
		waves += 1
		_send_wave(sim)
	_advance(sim)


## Called for a burst before its patch is gone. Returns extra spores.
func blast(_sim: DishSim, _x: float, _y: float) -> int:
	return 0


## Called for a cut.
func slash(_sim: DishSim, _from: Vector2, _to: Vector2) -> void:
	pass


## A rival colony is about to dissolve. True when the assault keeps it alive.
func shields(_sim: DishSim, _colony: int) -> bool:
	return false


## Where a burst helps right now, the most urgent spot first.
func burst_spots(_sim: DishSim) -> PackedVector2Array:
	return PackedVector2Array()


## The two ends of the cut that helps right now, empty without one.
func stroke() -> PackedVector2Array:
	return PackedVector2Array()


## Where pulling helps right now, ZERO without such a place.
func pull_spot() -> Vector2:
	return Vector2.ZERO


## Everything that is about to happen, as spot and share of the warning (z), for the view.
func warnings(_sim: DishSim) -> PackedVector3Array:
	return PackedVector3Array()


func _prepare(_sim: DishSim) -> void:
	pass


## Ticks between two waves.
func _pause() -> int:
	return 105


func _send_wave(_sim: DishSim) -> void:
	pass


func _advance(_sim: DishSim) -> void:
	pass


## A number that grows with the force of the stand, at least one.
func _count(most: int) -> int:
	return maxi(roundi(float(most) * force), 1)


func _announce(sim: DishSim, at: Vector2, reach: float) -> void:
	sim.events.add(SimEvents.Kind.STAND_MARK, at.x, at.y, 0.0, reach)


func _land(sim: DishSim, at: Vector2, reach: float) -> void:
	landed += 1
	sim.events.add(SimEvents.Kind.STAND_BLOW, at.x, at.y, 0.0, reach)


func _parry(sim: DishSim, at: Vector2, reach: float) -> void:
	parried += 1
	var food: float = PARRY_FOOD * float(sim.spec.dish + 1)
	sim.biomass += food
	sim.pruner.feed_rush(sim.params.parry_surge)
	sim.stand.gain(sim.params.parry_ring)
	sim.events.add(SimEvents.Kind.STAND_PARRY, at.x, at.y, food, reach)


## A spot on the mat, at most reach from the middle and away from the others. ZERO without one.
func _spot_on_mat(sim: DishSim, reach: float, others: PackedVector2Array, apart: float) -> Vector2:
	for attempt: int in 30:
		var out: Vector2 = Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU))
		var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		spot += out * sqrt(_rng.next_float()) * reach
		if sim.grid.count_kind_in_circle(spot.x, spot.y, 4.0, DishGrid.MYCELIUM) < 38:
			continue
		var free: bool = true
		for other: Vector2 in others:
			free = free and other.distance_to(spot) >= apart
		if free:
			return spot
	return Vector2.ZERO
