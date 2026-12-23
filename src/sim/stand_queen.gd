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


## With no mat close enough to burst, tips have to fight their way in.
func pull_spot() -> Vector2:
	return at if colony > 0 else Vector2.ZERO


func _pause() -> int:
	return 110


## Every wave is a daughter, falling like any strain of the lab.
func _send_wave(sim: DishSim) -> void:
	if waves > 1:
		sim.hazards.drops.summoned = sim.ticks > stunned_until - STUN + HUSH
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
		colony = sim.threats.land_queen(at.x, at.y, LANDING_RADIUS)
		_land(sim, at, LANDING_RADIUS)
	sim.threats.queen_pace = 0.0 if is_stunned(sim.ticks) else PACE * (0.5 + 0.5 * force)


func _throw_back(sim: DishSim) -> void:
	stunned_until = sim.ticks + STUN
	var freed: PackedInt32Array = sim.threats.shrink(colony, STUMP_RADIUS)
	for cell: int in freed:
		sim.wake_around(cell)
	_parry(sim, at, LANDING_RADIUS + sqrt(float(freed.size())) * 0.5)
