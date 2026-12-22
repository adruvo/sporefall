class_name RunResult
extends RefCounted
## Summary of one finished run, the only thing the save needs to know about it.

var dish: int = 0
var earned: int = 0
## The part of earned that was paid for the seconds to spare.
var time_bonus: int = 0
var coverage: float = 0.0
var consumed: bool = false
var best_chain: int = 0
var colonies_killed: int = 0
var nutrients_eaten: int = 0
var seconds: float = 0.0
## Challenges of Feats this run met, one bit each.
var feats: int = 0
## Filled when the run is booked: the mark of DishGoals this run was the first to reach
## (0 without one), what it paid, and the best coverage before the run.
var goal_reached: float = 0.0
var goal_reward: int = 0
var best_before: float = 0.0
## Challenges that were met for the first time, as bits, and what they paid.
var new_feats: int = 0
var feat_reward: int = 0


static func from_sim(sim: DishSim) -> RunResult:
	var result: RunResult = RunResult.new()
	result.dish = sim.spec.dish
	result.earned = sim.earned()
	result.time_bonus = sim.time_bonus
	result.coverage = 1.0 if sim.consumed else sim.grid.coverage()
	result.consumed = sim.consumed
	result.best_chain = sim.best_chain
	result.feats = Feats.done_in(sim)
	result.colonies_killed = sim.colonies_killed
	result.nutrients_eaten = sim.nutrients_eaten
	result.seconds = float(sim.ticks) / float(DishSim.TICKS_PER_SECOND)
	return result
