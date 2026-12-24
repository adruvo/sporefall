class_name LateRun
extends RefCounted
## One bot run of a colony that has grown everything it can by a dish, on its hardest tier.
## The balance test and tools/late_probe.gd compare play styles and fork sides with it.

## What a run is measured by. The first four say how good it was, the rest how it was played:
## EDGE is the share of the mat that lies open after four seconds, high for a net and low for
## a cushion. STAND is the second in which the dish began to fight back, LOW the least the
## colony held from then on, WAITED how long the ring stood still. SURGES counts the good
## cuts, RIVALS the seconds in which a rival lived, LOST the cells that enemies took. FURY is the
## worst step of it, PARRIED and LANDED count the blows of the last stand.
enum Score {
	TAKEN,
	SECONDS,
	COVERED,
	BIOMASS,
	STAND,
	EDGE,
	TIPS,
	SPORES,
	CUT,
	PULLED,
	SURGED,
	STRAINS,
	STORES,
	LOW,
	WAITED,
	SURGES,
	RIVALS,
	LOST,
	FURY,
	PARRIED,
	LANDED,
}

const EDGE_TICK: int = 120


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
) -> PackedFloat32Array:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(dish, DishDefs.MAX_TIER),
		MutationRules.params(levels(dish, wish), many_runs()),
		SimRng.new(seed_value * 31 + 7)
	)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(seed_value * 17 + 3), style)
	var score: PackedFloat32Array = PackedFloat32Array()
	score.resize(Score.size())
	var low: float = 1.0
	var cells: int = 0
	var surging: bool = false
	var second: float = 1.0 / float(DishSim.TICKS_PER_SECOND)
	while sim.phase != DishSim.Phase.ENDED:
		bot.act(sim)
		# What the player cuts and bursts is no loss.
		cells = sim.grid.mycelium_cells
		sim.step()
		score[Score.TIPS] += float(sim.tip_count)
		score[Score.PULLED] += second * float(sim.is_steering())
		if not sim.stand.is_active():
			# In the last stand every answered blow starts a surge, whatever has grown.
			score[Score.SURGED] += second * float(sim.pruner.is_surging())
		score[Score.STRAINS] += second * float(mini(sim.threats.strains_alive, 1))
		score[Score.SURGES] += float(int(sim.pruner.surge > 0.0 and not surging))
		surging = sim.pruner.surge > 0.0
		score[Score.RIVALS] += second * float(mini(sim.threats.colonies_alive, 1))
		score[Score.LOST] += float(maxi(cells - sim.grid.mycelium_cells, 0))
		if sim.ticks == EDGE_TICK:
			score[Score.EDGE] = _edge_share(sim.grid)
		if sim.stand.is_active():
			if score[Score.STAND] <= 0.0:
				score[Score.STAND] = float(sim.ticks) * second
			low = minf(low, sim.grid.coverage())
			var assault: StandAssault = sim.stand.assault
			score[Score.FURY] = maxf(score[Score.FURY], float(assault.fury_level()))
			score[Score.PARRIED] = float(assault.parried)
			score[Score.LANDED] = float(assault.landed)
			score[Score.WAITED] += second * float(not sim.stand.is_holding)
		score[Score.SPORES] += float(sim.events.count_of(SimEvents.Kind.SPORE_LAND))
		sim.events.clear()
	score[Score.TIPS] /= float(maxi(sim.ticks, 1))
	score[Score.TAKEN] = 1.0 if sim.consumed else 0.0
	score[Score.SECONDS] = float(sim.ticks) * second
	score[Score.COVERED] = 1.0 if sim.consumed else sim.grid.coverage()
	score[Score.BIOMASS] = float(sim.earned())
	score[Score.CUT] = float(sim.cells_pruned)
	score[Score.LOW] = low
	score[Score.STORES] = float(sim.stores.opened)
	return score


## Mean of every score over a number of seeds, by Score.
static func average(
	dish: int, wish: Dictionary[String, int], style: BotPlayer.Style, seeds: int, threads: int = 4
) -> PackedFloat32Array:
	var results: Array[PackedFloat32Array] = []
	for index: int in seeds:
		results.append(PackedFloat32Array())
	var work: Callable = func(index: int) -> void: results[index] = play(dish, wish, style, index)
	var group: int = WorkerThreadPool.add_group_task(work, seeds, threads)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var mean: PackedFloat32Array = PackedFloat32Array()
	mean.resize(Score.size())
	for score: PackedFloat32Array in results:
		for part: int in mean.size():
			mean[part] += score[part] / float(maxi(seeds, 1))
	return mean


## A colony that has everything has also been on every dish for a while.
static func many_runs() -> PackedInt32Array:
	var runs: PackedInt32Array = PackedInt32Array()
	runs.resize(DishDefs.DISH_COUNT)
	runs.fill(DishDefs.PRACTICE_RUNS)
	return runs


static func _edge_share(grid: DishGrid) -> float:
	var open: int = 0
	for cell: int in DishGrid.CELLS:
		if grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		for offset: int in DishGrid.NEIGHBORS:
			if grid.kind[cell + offset] == DishGrid.EMPTY:
				open += 1
				break
	return float(open) / float(maxi(grid.mycelium_cells, 1))
