class_name BotReflexes
extends RefCounted
## What the bot knows about the later dishes: swipe a swimmer, burst what the needle or a
## flash marked, stay where it is warm. About as quick as a person who has understood the
## dish, not quicker.

const REACT_TICKS: int = 24
const SWIPE: float = 5.0
## The bot sees a mark for this long before it reacts.
const NOTICE: float = 0.4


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
	return Vector2.ZERO


## Food out in the cold looks this many times farther away.
static func cold_detour(sim: DishSim, at: Vector2) -> float:
	return 2.0 - sim.hazards.frost.pace(at.x, at.y)
