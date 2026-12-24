class_name LastStand
extends RefCounted
## The climax of a run. A dish that is as good as taken fights back with an assault of its own
## (StandAssault), and the colony has to hold its ground until the ring on the rim is closed.
## The more time is left, the longer it takes: a young colony that gets there on the last second
## has won at once, a fully grown one has to earn its dish.

## Share of the clock that is left which the colony has to hold, and the most of it.
const SHARE: float = 0.5
const MOST_TICKS: float = 465.0
## The colony may fall this far below the goal before the ring stops closing.
const SLACK: float = 0.07
## Ticks of the ring that every tick below that line costs.
const BACK: float = 0.6

## Ticks to hold in all, 0 before the stand, and how many are done.
var total: int = 0
var held: float = 0.0
## False while a strain stands or too much ground is lost: the ring runs back.
var is_holding: bool = false
## What the dish does, null before the stand.
var assault: StandAssault


func is_active() -> bool:
	return total > 0


## 0 when the stand begins, 1 when the dish is taken.
func progress() -> float:
	return clampf(held / float(maxi(total, 1)), 0.0, 1.0) if is_active() else 0.0


func seconds_left() -> float:
	return (float(total) - held) / float(DishSim.TICKS_PER_SECOND)


## One tick. True once the dish is taken.
func step(sim: DishSim) -> bool:
	var share: float = sim.grid.coverage()
	if not is_active():
		if share < sim.spec.goal or sim.threats.strains_alive > 0:
			return false
		total = int(minf(float(sim.ticks_left) * SHARE, MOST_TICKS))
		if not is_active():
			return true
		assault = StandAssault.for_dish(sim.spec.dish, sim.hazards.rng())
		assault.begin(sim, float(total) / MOST_TICKS)
		sim.drive.wake(1.0)
		sim.events.add(SimEvents.Kind.STAND, DishGrid.CENTER, DishGrid.CENTER, seconds_left())
	assault.step(sim)
	var least: float = sim.spec.goal - SLACK - sim.params.stand_slack
	is_holding = sim.grid.coverage() >= least and sim.threats.strains_alive == 0
	held = minf(held + 1.0, float(total)) if is_holding else maxf(held - BACK, 0.0)
	return held >= float(total)


## An answered blow may close the ring a little further, one of a furious dish tears it open.
func gain(ticks: float) -> void:
	held = clampf(held + ticks, 0.0, float(total))


## Blows answered so far.
func answers() -> int:
	return assault.parried if assault != null else 0


## Both are called for the verbs of the player while the cells under them are still there.
func blast(sim: DishSim, x: float, y: float) -> int:
	return assault.blast(sim, x, y) if assault != null else 0


## Called where a heavy spore came down.
func crash(sim: DishSim, at: Vector2) -> int:
	return assault.crash(sim, at) if assault != null else 0


func slash(sim: DishSim, from: Vector2, to: Vector2) -> void:
	if assault != null:
		assault.slash(sim, from, to)


func shields(sim: DishSim, colony: int) -> bool:
	return assault != null and assault.shields(sim, colony)
