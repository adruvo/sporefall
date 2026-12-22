class_name Feats
extends RefCounted
## Goals beyond coverage: three per dish, each paid once. One asks for the trick of the dish,
## one for catching what the lab drops, one for a dish that falls with time to spare.

enum Kind { KILLS, BLOOMS, SHATTER, SWAT, CURES, LINES, CATCH, SPARE }

const PER_DISH: int = 3
const SPARE_SECONDS: int = 20
## The trick of every dish and how often it has to work in one run.
const TRICKS: Array[Kind] = [
	Kind.KILLS, Kind.BLOOMS, Kind.SHATTER, Kind.SWAT, Kind.CURES, Kind.LINES
]
const TRICK_COUNTS: Array[int] = [3, 4, 5, 8, 3, 3]
const REWARDS: PackedInt32Array = [90, 350, 700, 900, 1100, 1500]


static func kind(dish: int, index: int) -> Kind:
	match index:
		0:
			return TRICKS[clampi(dish, 0, TRICKS.size() - 1)]
		1:
			return Kind.CATCH
	return Kind.SPARE


static func needed(dish: int, index: int) -> int:
	match index:
		0:
			return TRICK_COUNTS[clampi(dish, 0, TRICK_COUNTS.size() - 1)]
		1:
			return 1 if dish == DishDefs.DISH_AGAR else 2
	return SPARE_SECONDS


static func reward(dish: int) -> int:
	return REWARDS[clampi(dish, 0, REWARDS.size() - 1)]


static func text_key(wanted: Kind) -> String:
	return "FEAT_%s" % Kind.keys()[wanted]


## How far a run has come with one feat, never more than it needs.
static func progress(sim: DishSim, index: int) -> int:
	return mini(_count(sim, kind(sim.spec.dish, index)), needed(sim.spec.dish, index))


## One bit per feat that the run has fulfilled.
static func done_in(sim: DishSim) -> int:
	var bits: int = 0
	for index: int in PER_DISH:
		if progress(sim, index) >= needed(sim.spec.dish, index):
			bits |= 1 << index
	return bits


static func _count(sim: DishSim, wanted: Kind) -> int:
	match wanted:
		Kind.KILLS:
			return sim.colonies_killed
		Kind.BLOOMS:
			return sim.blooms_eaten
		Kind.SHATTER:
			return sim.hazards.frost.shattered
		Kind.SWAT:
			return sim.hazards.stream.kills
		Kind.CURES:
			return sim.hazards.virus.cures
		Kind.LINES:
			return sim.hazards.lines.count() - sim.hazards.lines.lines_left
		Kind.CATCH:
			return sim.hazards.drops.caught
	return int(sim.seconds_left()) if sim.consumed else 0
