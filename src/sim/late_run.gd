class_name LateRun
extends RefCounted
## One bot run of a colony that has grown everything it can by a dish, on its hardest tier.
## The balance test and tools/late_probe.gd compare play styles and fork sides with it.


## Every mutation up to a dish at its top level. wish names the side of a fork to take, all
## other forks grow their first side.
static func levels(dish: int, wish: Dictionary[String, int] = {}) -> Dictionary[String, int]:
	var grown: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		if def.dish_required > dish or wish.has(def.other_side) or grown.has(def.other_side):
			continue
		grown[def.id] = def.max_level
	return grown


static func play(
	dish: int, wish: Dictionary[String, int], style: BotPlayer.Style, seed_value: int
) -> DishSim:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(dish, DishDefs.MAX_TIER),
		MutationRules.params(levels(dish, wish)),
		SimRng.new(seed_value * 31 + 7)
	)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(seed_value * 17 + 3), style)
	while sim.phase != DishSim.Phase.ENDED:
		bot.act(sim)
		sim.step()
		sim.events.clear()
	return sim


## Share of runs that consumed the dish (x), mean seconds a run took (y), mean coverage (z)
## and mean biomass (w).
static func average(
	dish: int, wish: Dictionary[String, int], style: BotPlayer.Style, seeds: int, threads: int = 4
) -> Vector4:
	var scores: PackedVector4Array = PackedVector4Array()
	scores.resize(seeds)
	var results: Array[Vector4] = []
	results.assign(Array(scores))
	var work: Callable = func(index: int) -> void:
		var sim: DishSim = play(dish, wish, style, index)
		results[index] = Vector4(
			1.0 if sim.consumed else 0.0,
			float(sim.ticks) / float(DishSim.TICKS_PER_SECOND),
			1.0 if sim.consumed else sim.grid.coverage(),
			float(sim.earned())
		)
	var group: int = WorkerThreadPool.add_group_task(work, seeds, threads)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var total: Vector4 = Vector4.ZERO
	for score: Vector4 in results:
		total += score
	return total / float(maxi(seeds, 1))
