class_name BotReflexes
extends RefCounted
## What the bot knows about the later dishes: swipe a swimmer, burst what the needle or a
## flash marked, stay where it is warm. About as quick as a person who has understood the
## dish, not quicker.

const REACT_TICKS: int = 24
const SWIPE: float = 5.0
## The bot sees a mark for this long before it reacts.
const NOTICE: float = 0.4
const SEVER_TICKS: int = 72
const SEVER_LENGTH: float = 16.0
## How much closer than it is a strain looks to the bot.
const STRAIN_FIRST: float = 0.3


## Swipes across one swimmer that grazes on the colony.
static func slash_swimmer(sim: DishSim) -> bool:
	var stream: StreamField = sim.hazards.stream
	for index: int in stream.swimmer_back.size():
		if stream.swimmer_back[index] != 0:
			continue
		var at: Vector2 = Vector2(stream.swimmer_x[index], stream.swimmer_y[index])
		if sim.grid.count_kind_in_circle(at.x, at.y, 5.0, DishGrid.MYCELIUM) == 0:
			continue
		sim.prune(at - Vector2(SWIPE, 0.0), at + Vector2(SWIPE, 0.0))
		return true
	return false


## A marked spot that is worth a burst, ZERO without one.
static func urgent_burst(sim: DishSim) -> Vector2:
	var virus: VirusFront = sim.hazards.virus
	if virus.mark_progress(sim.ticks) > NOTICE:
		if sim.can_burst(virus.mark_at.x, virus.mark_at.y):
			return virus.mark_at
	var drops: StrainDrops = sim.hazards.drops
	if drops.progress(sim.ticks) > NOTICE:
		if sim.can_burst(drops.mark_at.x, drops.mark_at.y):
			return drops.mark_at
	return _beside_strain(sim)


## The burst that answers the last stand right now, ZERO without one.
static func stand_burst(sim: DishSim) -> Vector2:
	if not sim.stand.is_active():
		return Vector2.ZERO
	for spot: Vector2 in sim.stand.assault.burst_spots(sim):
		for near: Vector2 in [spot, spot + Vector2(3.0, 0.0), spot - Vector2(3.0, 0.0)]:
			if sim.can_burst(near.x, near.y):
				return near
	return Vector2.ZERO


static func answer_with_cut(sim: DishSim) -> bool:
	if not sim.stand.is_active():
		return false
	var line: PackedVector2Array = sim.stand.assault.stroke()
	if line.is_empty():
		return false
	sim.prune(line[0], line[1])
	return true


## Holds the pull where the last stand asks for it, energy or not. A strain on the mat comes
## first: the ring waits for it.
static func answer_with_pull(sim: DishSim) -> bool:
	if not sim.stand.is_active() or sim.threats.strains_alive > 0:
		return false
	var spot: Vector2 = sim.stand.assault.pull_spot()
	if spot == Vector2.ZERO:
		return false
	sim.set_steer(true, spot.x, spot.y)
	return true


## A store of food that can be burst open, ZERO without one.
static func full_store(sim: DishSim) -> Vector2:
	for spot: Vector2 in sim.stores.spots:
		if sim.can_burst(spot.x, spot.y):
			return spot
	return Vector2.ZERO


## A patch from which a throw reaches something that threatens the colony, ZERO without one.
static func aimed_burst(sim: DishSim) -> Vector2:
	var reach: float = sim.params.burst_range * sim.params.burst_reach
	for danger: Vector2 in sim.hazards.dangers(sim):
		for side: int in 6:
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(side) / 6.0)
			for share: float in [0.35, 0.75]:
				var spot: Vector2 = danger + out * reach * share
				if DishGrid.inside_dish(spot.x, spot.y) and sim.can_burst(spot.x, spot.y):
					return spot
	return Vector2.ZERO


## A patch right next to the core of a strain, ZERO without one.
static func _beside_strain(sim: DishSim) -> Vector2:
	if sim.threats.strains_alive <= 0:
		return Vector2.ZERO
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if not sim.threats.is_strain(colony) or not sim.threats.is_colony_alive(colony):
			continue
		var core: Vector2 = sim.threats.core_position(colony)
		for side: int in 8:
			var spot: Vector2 = core + Vector2.RIGHT.rotated(TAU * float(side) / 8.0) * 8.5
			if DishGrid.inside_dish(spot.x, spot.y) and sim.can_burst(spot.x, spot.y):
				return spot
	return Vector2.ZERO


## One stroke across a strain, a little beside its core.
static func sever_strain(sim: DishSim) -> bool:
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if not sim.threats.is_strain(colony) or not sim.threats.is_colony_alive(colony):
			continue
		if sim.threats.colony_cells(colony) < 160:
			continue
		var side: float = float(sim.ticks % 360) / 360.0 * TAU
		var out: Vector2 = Vector2.RIGHT.rotated(side)
		var middle: Vector2 = sim.threats.core_position(colony) + out * 4.0
		var half: Vector2 = out.orthogonal() * SEVER_LENGTH * 0.5
		sim.prune(middle - half, middle + half)
		return true
	return false


## Food out in the cold looks this many times farther away.
static func cold_detour(sim: DishSim, at: Vector2) -> float:
	return 2.0 - sim.hazards.frost.pace(at.x, at.y)
