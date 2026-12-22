class_name LastStand
extends RefCounted
## The climax of a run. A dish that is as good as taken fights back with everything it has,
## and the colony has to hold its ground until the ring on the rim is closed. The more time
## is left, the longer it takes: a young colony that gets there on the last second has won at
## once, a fully grown one has to earn its dish.

## Share of the clock that is left which the colony has to hold, and the most of it.
const SHARE: float = 0.4
const MOST_TICKS: float = 330.0
## The colony may fall this far below the goal before the ring stops closing.
const SLACK: float = 0.06
## What the stand adds to the pressure of every hazard.
const FURY: float = 0.8

## Ticks to hold in all, 0 before the stand, and how many are done.
var total: int = 0
var held: int = 0
## False while a strain stands or too much ground is lost: the ring waits.
var is_holding: bool = false


func is_active() -> bool:
	return total > 0


## 0 when the stand begins, 1 when the dish is taken.
func progress() -> float:
	return clampf(float(held) / float(maxi(total, 1)), 0.0, 1.0) if is_active() else 0.0


func seconds_left() -> float:
	return float(total - held) / float(DishSim.TICKS_PER_SECOND)


## One tick. True once the dish is taken.
func step(sim: DishSim) -> bool:
	var share: float = sim.grid.coverage()
	if not is_active():
		if share < sim.spec.goal or sim.threats.strains_alive > 0:
			return false
		total = int(minf(float(sim.ticks_left) * SHARE, MOST_TICKS))
		if not is_active():
			return true
		sim.hazards.rage(
			sim.ticks, float(total) / MOST_TICKS, sim.spec.poison * sim.params.poison_share
		)
		sim.drive.wake(1.0)
		sim.events.add(SimEvents.Kind.STAND, DishGrid.CENTER, DishGrid.CENTER, seconds_left())
	is_holding = share >= sim.spec.goal - SLACK and sim.threats.strains_alive == 0
	held += int(is_holding)
	return held >= total
