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
## A dish that is answered quickly gets angry: a wave's worth of blows is one step of fury, and a
## single blow that lands calms it down at once. So it is the good player who meets the worst of a
## dish, and somebody who struggles is left with the plain assault.
const MOST_FURY: float = 3.0
## Fury of a blow answered at once, and how much less it is for one answered at the last moment.
const QUICK: float = 2.0
const SLOW: float = 2.3
const MOST_STING: float = 1.5
## Share of the biomass that every step of fury adds to an answered blow.
const FURY_PAY: float = 0.5
## Ticks of the ring that a blow costs, by every step of fury above the first.
const RING_LOSS: float = 150.0
## Blows in a row that got through before the next wave is one smaller.
const CARELESS_AFTER: int = 2

## 1 for the longest stand, less for a colony that got here late.
var force: float = 0.0
var waves: int = 0
## Blows that were answered in time and blows that landed.
var parried: int = 0
var landed: int = 0
## 0 to MOST_FURY.
var fury: float = 0.0

var _rng: SimRng
var _next_wave: int = 0
## Blows that landed since the last answer.
var _in_a_row: int = 0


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


## Whole steps of fury, for the panel and the price of a blow.
func fury_level() -> int:
	return int(fury + 0.01)


## Fury cools by itself: only somebody who answers blow after blow keeps it up.
func _cool() -> void:
	fury = maxf(fury - 1.0 / float(_calm_ticks()), 0.0)


## Ticks in which one step of fury is gone.
func _calm_ticks() -> int:
	return int(170.0 * _blows())


## Share of the warning that has passed.
func _late(sim: DishSim, due_at: int, time: int) -> float:
	return clampf(1.0 - float(due_at - sim.ticks) / float(time), 0.0, 1.0)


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
	_cool()


## Called for a burst before its patch is gone. Returns extra spores.
func blast(_sim: DishSim, _x: float, _y: float) -> int:
	return 0


## Called where the heavy spore of a mortar comes down: it answers a blow from afar.
func crash(sim: DishSim, at: Vector2) -> int:
	return mini(blast(sim, at.x, at.y), 1)


## What a mortar should aim at, the most urgent first.
func heavy_spots(sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for mark: Vector3 in warnings(sim):
		spots.append(Vector2(mark.x, mark.y))
	return spots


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


## Quick answers that make one step of fury.
func _blows() -> float:
	return 1.0


## Fury as the waves feel it: the first step is a warning, the last one a storm. A short stand
## never gets there.
func _heat() -> float:
	return fury * fury / MOST_FURY * force


## Ticks between two waves.
func _pause() -> int:
	return 105


func _send_wave(_sim: DishSim) -> void:
	pass


func _advance(_sim: DishSim) -> void:
	pass


## A number that grows with the force of the stand, at least one. A dish whose last blows all got
## through sends one less, but only to somebody who is trying.
func _count(most: int) -> int:
	var spared: int = int(parried > 0 and _in_a_row >= CARELESS_AFTER)
	return maxi(roundi(float(most) * force) - spared, 1)


func _announce(sim: DishSim, at: Vector2, reach: float) -> void:
	sim.events.add(SimEvents.Kind.STAND_MARK, at.x, at.y, 0.0, reach)


func _land(sim: DishSim, at: Vector2, reach: float) -> void:
	landed += 1
	_in_a_row += 1
	# A furious dish tears the ring open again, a calm one only takes ground.
	sim.stand.gain(-RING_LOSS * maxf(float(fury_level() - 1), 0.0))
	fury = 0.0
	sim.events.add(SimEvents.Kind.STAND_BLOW, at.x, at.y, 0.0, reach)


## late is how much of the time for an answer had passed, 0 to 1: a quick one stings more.
func _parry(sim: DishSim, at: Vector2, reach: float, late: float) -> void:
	parried += 1
	_in_a_row = 0
	var food: float = PARRY_FOOD * float(sim.spec.dish + 1)
	food *= 1.0 + FURY_PAY * float(fury_level())
	var before: int = fury_level()
	var sting: float = clampf(QUICK - SLOW * late, 0.0, MOST_STING)
	fury = minf(fury + sting / _blows(), MOST_FURY)
	if fury_level() > before:
		sim.events.add(SimEvents.Kind.STAND_FURY, at.x, at.y, float(fury_level()))
	sim.biomass += food
	sim.pruner.feed_rush(sim.params.parry_surge)
	# In a storm an answer closes less of the ring.
	sim.stand.gain(sim.params.parry_ring / (1.0 + 1.5 * maxf(fury - 1.0, 0.0)))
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
