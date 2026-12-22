class_name CampaignBot
extends RefCounted
## Plays the whole loop on a save: run, bank the biomass, buy the cheapest mutations, run
## again. The balance test and tools/balance_probe.gd use it to watch the economy.

var log_lines: PackedStringArray = PackedStringArray()
var runs_played: int = 0
## Run number on which each dish was consumed, by dish. Missing when it never was.
var consumed_on_run: Dictionary[int, int] = {}
var earned_per_run: PackedInt32Array = PackedInt32Array()
var coverage_per_run: PackedFloat32Array = PackedFloat32Array()
var seconds_per_run: PackedFloat32Array = PackedFloat32Array()

var _seed: int = 0
var _style: BotPlayer.Style = BotPlayer.Style.ACTIVE


func _init(seed_value: int, style: BotPlayer.Style = BotPlayer.Style.ACTIVE) -> void:
	_seed = seed_value
	_style = style


## Plays one run of the current dish with a bot and books it. Returns the result.
func play_run(data: Dictionary) -> RunResult:
	var dish: int = SaveProfile.current_dish(data)
	var tier: int = DishDefs.tier_for_runs(SaveProfile.dish_runs(data, dish), dish)
	var params: RunParams = MutationRules.params(
		SaveProfile.mutation_levels(data), SaveProfile.practice_by_dish(data)
	)
	var rng: SimRng = SimRng.new(_seed * 1000 + runs_played)
	var sim: DishSim = DishSim.new(DishDefs.spec(dish, tier), params, rng)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(_seed * 7919 + runs_played), _style)
	var guard: int = params.run_ticks + 10
	while sim.phase != DishSim.Phase.ENDED and guard > 0:
		guard -= 1
		bot.act(sim)
		sim.step()
		sim.events.clear()
	var result: RunResult = RunResult.from_sim(sim)
	SaveProfile.record_run(data, result)
	runs_played += 1
	earned_per_run.append(result.earned)
	coverage_per_run.append(result.coverage)
	seconds_per_run.append(result.seconds)
	if result.consumed and not consumed_on_run.has(dish):
		consumed_on_run[dish] = runs_played
	log_lines.append(
		(
			"run %2d dish %d tier %d: cover %5.1f%% earned %4d chain %d kills %d bank %d"
			% [
				runs_played,
				dish,
				tier,
				result.coverage * 100.0,
				result.earned,
				result.best_chain,
				result.colonies_killed,
				SaveProfile.biomass(data)
			]
		)
	)
	return result


## Buys the cheapest affordable node again and again. Returns how many levels it bought.
func spend(data: Dictionary) -> int:
	var bought: int = 0
	while true:
		var levels: Dictionary[String, int] = SaveProfile.mutation_levels(data)
		var best: MutationDef = MutationRules.cheapest(levels, SaveProfile.top_dish(data))
		if best == null or not SaveProfile.buy_mutation(data, best):
			return bought
		bought += 1
	return bought


## Plays every dish in order. Returns true when the last one was consumed.
func play_campaign(data: Dictionary, last_dish: int, max_runs: int) -> bool:
	for dish: int in last_dish + 1:
		if not play_until_consumed(data, dish, max_runs):
			return false
	return true


## Runs a dish took, -1 when it was never consumed.
func runs_on(dish: int) -> int:
	if not consumed_on_run.has(dish):
		return -1
	return consumed_on_run[dish] - (consumed_on_run[dish - 1] if dish > 0 else 0)


## Plays runs with shopping in between until the dish is consumed or max_runs is reached.
func play_until_consumed(data: Dictionary, dish: int, max_runs: int) -> bool:
	SaveProfile.set_current_dish(data, dish)
	for run: int in max_runs:
		var result: RunResult = play_run(data)
		spend(data)
		if result.consumed:
			return true
	return false
