extends SceneTree
## Measures the balance with bots.
##   godot --headless --path . -s res://tools/balance_probe.gd               campaigns
##   ... -- --seeds=64 --styles=ACTIVE,NOVICE --dish1 --runs                 more detail
##   ... -- --nodes --seeds=64                                               every mutation
## Campaigns: runs until each dish falls, per play style. Nodes: what the top level of one
## mutation changes in a single run, against the same colony without it.

## A colony after about two runs of dish 1 and one after about five. Stronger ones fill
## the dish anyway, which hides what a mutation does.
const EARLY: Dictionary[String, int] = {"vigor": 1, "appetite": 1, "energy": 1}
const MIDDLE: Dictionary[String, int] = {
	"vigor": 2, "pace": 1, "dense": 1, "appetite": 1, "burst": 1, "enzymes": 1, "energy": 1
}

const MAX_RUNS: int = 40
const THREADS: int = 5

var _seeds: int = 8
var _last_dish: int = DishDefs.DISH_COUNT - 1


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: String = DevTools.argument(arguments, "--seeds")
	if not wanted.is_empty():
		_seeds = wanted.to_int()
	if arguments.has("--dish1"):
		_last_dish = DishDefs.DISH_AGAR
	# Shared tables are built on first use; do that before the threads ask for them.
	MutationDefs.all()
	DishGrid.new()
	if arguments.has("--nodes"):
		_probe_nodes("early", EARLY, 1)
		_probe_nodes("middle", MIDDLE, 3)
	else:
		var names: String = DevTools.argument(arguments, "--styles")
		if names.is_empty():
			names = ",".join(PackedStringArray(BotPlayer.Style.keys()))
		for style_name: String in names.split(","):
			var style: BotPlayer.Style = BotPlayer.Style[style_name]
			_probe_campaign(style, arguments.has("--runs"))
	quit(0)


func _probe_campaign(style: BotPlayer.Style, all_runs: bool) -> void:
	var first: PackedInt32Array = PackedInt32Array()
	var start: int = Time.get_ticks_msec()
	var coverage: PackedFloat32Array = PackedFloat32Array()
	coverage.resize(8)
	var marks: PackedInt32Array = PackedInt32Array()
	var bots: Array[CampaignBot] = []
	for seed_index: int in _seeds:
		bots.append(CampaignBot.new(seed_index + 100, style))
	_in_parallel(func(index: int) -> void: _play_campaign(bots[index]))
	for bot: CampaignBot in bots:
		var done: int = bot.consumed_on_run.get(DishDefs.DISH_AGAR, MAX_RUNS)
		first.append(done)
		marks.append(_first_mark(bot))
		for run: int in mini(coverage.size(), done):
			coverage[run] += bot.coverage_per_run[run] / float(_seeds)
		if all_runs:
			print("\n".join(bot.log_lines))
	var shares: PackedStringArray = PackedStringArray()
	for share: float in coverage:
		shares.append("%d" % roundi(share * 100.0))
	print(
		(
			"%-9s first mark: %s  dish 1: %s  mean coverage of runs 1-8: %s  (%.0f s)"
			% [
				BotPlayer.Style.keys()[style],
				_spread(marks),
				_spread(first),
				" ".join(shares),
				float(Time.get_ticks_msec() - start) / 1000.0
			]
		)
	)
	_report_dishes(bots)


## Runs per dish and seconds of play up to the ending.
func _report_dishes(bots: Array[CampaignBot]) -> void:
	for dish: int in range(1, _last_dish + 1):
		var runs: PackedInt32Array = PackedInt32Array()
		for bot: CampaignBot in bots:
			if bot.runs_on(dish) >= 0:
				runs.append(bot.runs_on(dish))
		print("          dish %d: %s, %d of %d" % [dish + 1, _spread(runs), runs.size(), _seeds])
	var seconds: float = 0.0
	var total: int = 0
	for bot: CampaignBot in bots:
		total += bot.runs_played
		for run_seconds: float in bot.seconds_per_run:
			seconds += run_seconds
	print(
		(
			"          whole campaign: %.1f runs, %.0f minutes inside runs"
			% [float(total) / float(_seeds), seconds / float(_seeds) / 60.0]
		)
	)


## Run in which the first mark on the rim was reached.
func _first_mark(bot: CampaignBot) -> int:
	for run: int in bot.runs_played:
		if bot.coverage_per_run[run] >= DishGoals.STEPS[0]:
			return run + 1
	return MAX_RUNS


func _play_campaign(bot: CampaignBot) -> void:
	var data: Dictionary = SaveMigrations.defaults()
	bot.play_campaign(data, _last_dish, MAX_RUNS)


func _in_parallel(work: Callable) -> void:
	var group: int = WorkerThreadPool.add_group_task(work, _seeds, THREADS)
	WorkerThreadPool.wait_for_group_task_completion(group)


## Mean, minimum and maximum of a list of run counts.
func _spread(values: PackedInt32Array) -> String:
	if values.is_empty():
		return "-"
	var sorted: PackedInt32Array = values.duplicate()
	sorted.sort()
	var total: int = 0
	for value: int in values:
		total += value
	var mean: float = float(total) / float(values.size())
	return "mean %.1f (%d to %d)" % [mean, sorted[0], sorted[sorted.size() - 1]]


func _probe_nodes(title: String, base: Dictionary[String, int], tier: int) -> void:
	var bare: Vector2 = _average(base, tier)
	print("%s colony: coverage %.1f%%, biomass %.0f" % [title, bare.x * 100.0, bare.y])
	for def: MutationDef in MutationDefs.all():
		if def.dish_required > 0:
			continue
		var without: Dictionary[String, int] = base.duplicate()
		without.erase(def.id)
		var from: Vector2 = _average(without, tier) if base.has(def.id) else bare
		var with: Dictionary[String, int] = base.duplicate()
		with[def.id] = def.max_level
		var to: Vector2 = _average(with, tier)
		print(
			(
				"  %-10s coverage %+5.1f points, biomass %+5.0f%%"
				% [def.id, (to.x - from.x) * 100.0, (to.y / from.y - 1.0) * 100.0]
			)
		)


## Mean coverage and biomass of single runs on dish 1.
func _average(levels: Dictionary[String, int], tier: int) -> Vector2:
	var results: Array[RunResult] = []
	for seed_index: int in _seeds:
		results.append(RunResult.new())
	_in_parallel(func(index: int) -> void: _play_once(levels, tier, index, results[index]))
	var total: Vector2 = Vector2.ZERO
	for result: RunResult in results:
		total += Vector2(result.coverage, result.earned)
	return total / float(_seeds)


func _play_once(
	levels: Dictionary[String, int], tier: int, seed_index: int, result: RunResult
) -> void:
	var sim: DishSim = DishSim.new(
		DishDefs.spec(DishDefs.DISH_AGAR, tier),
		MutationRules.params(levels),
		SimRng.new(seed_index + 500)
	)
	var bot: BotPlayer = BotPlayer.new(SimRng.new(seed_index + 900))
	while sim.phase != DishSim.Phase.ENDED:
		bot.act(sim)
		sim.step()
		sim.events.clear()
	result.coverage = 1.0 if sim.consumed else sim.grid.coverage()
	result.earned = sim.earned()
