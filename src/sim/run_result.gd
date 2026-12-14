class_name RunResult
extends RefCounted
## Summary of one finished run, the only thing the save needs to know about it.

var dish: int = 0
var earned: int = 0
var coverage: float = 0.0
var consumed: bool = false
var best_chain: int = 0
var colonies_killed: int = 0
var nutrients_eaten: int = 0
var seconds: float = 0.0
## Filled when the run is booked: the mark of DishGoals this run was the first to reach
## (0 without one), what it paid, and the best coverage before the run.
var goal_reached: float = 0.0
var goal_reward: int = 0
var best_before: float = 0.0


static func from_sim(sim: DishSim) -> RunResult:
	var result: RunResult = RunResult.new()
	result.dish = sim.spec.dish
	result.earned = sim.earned()
	result.coverage = 1.0 if sim.consumed else sim.grid.coverage()
	result.consumed = sim.consumed
	result.best_chain = sim.best_chain
	result.colonies_killed = sim.colonies_killed
	result.nutrients_eaten = sim.nutrients_eaten
	result.seconds = float(sim.ticks) / float(DishSim.TICKS_PER_SECOND)
	return result
