class_name StandQueen
extends StandAssault
## The last stand of the agar plate: a rival queen comes down in the middle of the mat. She
## cannot be killed. She swallows the mat from inside and calls daughters that hold up the
## ring. A burst beside her crown, or pulled tips that get into it, throw her back to a stump, and
## a queen that was struck a moment ago has no daughter to send.

const WARNING: int = 60
const LANDING_RADIUS: float = 8.0
## What is left of her after a blow, and how long she is stunned by it.
const STUMP_RADIUS: float = 6.0
const STUN: int = 42
## So long after a blow she calls nobody.
const HUSH: int = 50
## So many ticks awake and she has eaten her fill: that is a blow that landed. A step of fury
## takes HOT_PATIENCE of them away.
const PATIENCE: int = 52
const HOT_PATIENCE: float = 11.0
## What a step of fury adds to her hunger, and takes from the ticks she is stunned, keeps quiet
## and waits between two daughters.
const HOT_PACE: float = 0.35
const HOT_STUN: float = 7.0
const HOT_HUSH: float = 8.0
const HOT_PAUSE: float = 25.0
## How far from her edge a burst may be and still shake her.
const EDGE_REACH: float = 1.0
const SPOT_REACH: float = 34.0
## Cells she eats per tick, at full force.
const PACE: float = 42.0
const FIRST_DAUGHTER: int = 70

var at: Vector2 = Vector2.ZERO
## Number of her colony, 0 before she is down.
var colony: int = 0
var lands_on: int = -1
var stunned_until: int = 0
var struck_at: int = -HUSH

var _fed: bool = false


func warnings(sim: DishSim) -> PackedVector3Array:
	if lands_on < 0:
		return PackedVector3Array()
	var share: float = 1.0 - float(lands_on - sim.ticks) / float(WARNING)
	return PackedVector3Array([Vector3(at.x, at.y, clampf(share, 0.0, 1.0))])


func is_stunned(tick: int) -> bool:
	return tick < stunned_until


## How far she reaches, as if she were round.
func body(sim: DishSim) -> float:
	if colony == 0:
		return 0.0
	return sqrt(float(sim.threats.colony_cells(colony)) / PI)


func shields(sim: DishSim, hit: int) -> bool:
	if hit != colony or colony == 0:
		return false
	if not is_stunned(sim.ticks):
		_throw_back(sim)
	return true


func blast(sim: DishSim, x: float, y: float) -> int:
	if colony == 0 or is_stunned(sim.ticks):
		return 0
	if at.distance_to(Vector2(x, y)) > body(sim) + sim.params.burst_radius + EDGE_REACH:
		return 0
	_throw_back(sim)
	return StrainDrops.CATCH_SPORES


func burst_spots(sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	if colony == 0 or is_stunned(sim.ticks):
		return spots
	for off: float in [EDGE_REACH - 0.5, 0.5]:
		var ring: float = body(sim) + sim.params.burst_radius + off
		for side: int in 12:
			var spot: Vector2 = at + Vector2.RIGHT.rotated(TAU * float(side) / 12.0) * ring
			if DishGrid.inside_dish(spot.x, spot.y) and sim.can_burst(spot.x, spot.y):
				spots.append(spot)
				return spots
	return spots


## Her daughters hold up the ring, so they come first.
func heavy_spots(sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	for other: int in range(1, sim.threats.colony_count() + 1):
		if other != colony and sim.threats.is_colony_alive(other) and sim.threats.is_strain(other):
			spots.append(sim.threats.core_position(other))
	if colony > 0 and not is_stunned(sim.ticks):
		spots.append(at)
	return spots


## With no mat close enough to burst, tips have to fight their way in.
func pull_spot() -> Vector2:
	return at if colony > 0 else Vector2.ZERO


func _blows() -> float:
	return 2.0


func _pause() -> int:
	return 135 - int(HOT_PAUSE * _heat())


## Every wave is a daughter, falling like any strain of the lab.
func _send_wave(sim: DishSim) -> void:
	if waves > 1:
		sim.hazards.drops.summoned = sim.ticks > struck_at + HUSH - int(HOT_HUSH * _heat())
		return
	at = _spot_on_mat(sim, SPOT_REACH, PackedVector2Array(), 0.0)
	if at == Vector2.ZERO:
		at = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	lands_on = sim.ticks + WARNING
	_next_wave = sim.ticks + WARNING + FIRST_DAUGHTER
	_announce(sim, at, LANDING_RADIUS)


func _advance(sim: DishSim) -> void:
	if lands_on >= 0 and sim.ticks >= lands_on:
		lands_on = -1
		stunned_until = sim.ticks
		colony = sim.threats.land_queen(at.x, at.y, LANDING_RADIUS)
		_land(sim, at, LANDING_RADIUS)
	var hunger: float = PACE * (0.5 + 0.5 * force) * (1.0 + HOT_PACE * _heat())
	if colony > 0 and not _fed and sim.ticks >= stunned_until + _patience():
		_fed = true
		_land(sim, at, LANDING_RADIUS)
	sim.threats.queen_pace = 0.0 if is_stunned(sim.ticks) else hunger


func _patience() -> int:
	return PATIENCE - int(HOT_PATIENCE * _heat())


func _throw_back(sim: DishSim) -> void:
	var late: float = _late(sim, stunned_until + _patience(), _patience())
	struck_at = sim.ticks
	_fed = false
	stunned_until = sim.ticks + STUN - int(HOT_STUN * _heat())
	var freed: PackedInt32Array = sim.threats.shrink(colony, STUMP_RADIUS)
	for cell: int in freed:
		sim.wake_around(cell)
	_parry(sim, at, LANDING_RADIUS + sqrt(float(freed.size())) * 0.5, late)
