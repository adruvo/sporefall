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
