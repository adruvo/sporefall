extends SceneTree
## Late runs: a colony with every mutation of its dish on the hardest tier, played by every
## style, and both sides of every fork against each other.
##   godot --headless --path . -s res://tools/late_probe.gd -- --seeds=12            styles
##   ... -- --style=0,2 --dish=2    only these styles, only this dish (0 to 5)
##   ... -- --hands --seeds=6       every side with the hand it wants and with the other one
##   ... -- --forks --seeds=24      forks, --only=runner for a single one (--hands too)
## Styles: how often the dish fell, after how many seconds it began to fight back and fell,
## the mean coverage and biomass. Forks: seconds and biomass per dish, then the numbers that
## show how the side was played, as means over all dishes.

const THREADS: int = 4
## What shows how a side was played.
const SHOWN: Array[LateRun.Score] = [
	LateRun.Score.EDGE,
	LateRun.Score.TIPS,
	LateRun.Score.SPORES,
	LateRun.Score.CUT,
	LateRun.Score.SURGES,
	LateRun.Score.SURGED,
	LateRun.Score.PULLED,
	LateRun.Score.RIVALS,
	LateRun.Score.LOST,
	LateRun.Score.STORES,
]
## The hand that each side is made for, and a side of another fork that goes with the first and
## with the second hand (test/unit/fork_hands_test.gd holds the numbers).
const HANDS: Array[Array] = [
	["runner", BotPlayer.Style.PULLER, "cushion", BotPlayer.Style.CUTTER],
	["glutton", BotPlayer.Style.PULLER, "hoarder", BotPlayer.Style.BURSTER, "cloud", "cloud"],
	["cloud", BotPlayer.Style.BURSTER, "mortar", BotPlayer.Style.AIMER, "cushion", "runner"],
	["parasite", BotPlayer.Style.ACTIVE, "fortress", BotPlayer.Style.HEEDLESS],
	["shepherd", BotPlayer.Style.PULLER, "reaper", BotPlayer.Style.CUTTER, "runner", "cushion"],
]
const SHARES: Array[LateRun.Score] = [LateRun.Score.EDGE]

var _seeds: int = 12
var _dishes: Array = range(DishDefs.DISH_COUNT)


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: String = DevTools.argument(arguments, "--seeds")
	if not wanted.is_empty():
		_seeds = wanted.to_int()
	wanted = DevTools.argument(arguments, "--dish")
	if not wanted.is_empty():
		_dishes = [wanted.to_int()]
	if arguments.has("--hands"):
		_hands(DevTools.argument(arguments, "--only"))
	elif arguments.has("--forks"):
		_forks(DevTools.argument(arguments, "--only"))
	else:
		var only: String = DevTools.argument(arguments, "--style")
		for style: BotPlayer.Style in BotPlayer.Style.values():
			if not only.is_empty() and not only.split(",").has(str(style)):
				continue
			var line: String = "%-9s" % BotPlayer.Style.keys()[style]
			for dish: int in _dishes:
				var score: PackedFloat32Array = LateRun.average(dish, {}, style, _seeds, THREADS)
				line += (
					" | %3d%% %4.1f>%4.1fs %3d%% %5d low %2d wait %.1f fury %.1f, %.1f:%.1f"
					% [
						roundf(score[LateRun.Score.TAKEN] * 100.0),
						score[LateRun.Score.STAND],
						score[LateRun.Score.SECONDS],
						score[LateRun.Score.COVERED] * 100.0,
						score[LateRun.Score.BIOMASS],
						score[LateRun.Score.LOW] * 100.0,
						score[LateRun.Score.WAITED],
						score[LateRun.Score.FURY],
						score[LateRun.Score.PARRIED],
						score[LateRun.Score.LANDED]
					]
				)
			print(line)
	quit(0)


func _hands(only: String) -> void:
	for pair: Array in HANDS:
		if not only.is_empty() and not only.split(",").has(str(pair[0])):
			continue
		for hand: BotPlayer.Style in [pair[1], pair[3]]:
			for side: String in [pair[0], pair[2]]:
				var line: String = "%-9s %-9s" % [BotPlayer.Style.keys()[hand], side]
				var wish: Dictionary[String, int] = {side: 1}
				if pair.size() > 5:
					wish[str(pair[4 if hand == pair[1] else 5])] = 1
				var total: float = 0.0
				var food: float = 0.0
				for dish: int in _dishes:
					var score: PackedFloat32Array = LateRun.average(
						dish, wish, hand, _seeds, THREADS
					)
					total += score[LateRun.Score.SECONDS] / float(_dishes.size())
					food += score[LateRun.Score.BIOMASS] / float(_dishes.size())
					line += (
						" | %3d%% %4.1f>%4.1fs"
						% [
							roundf(score[LateRun.Score.TAKEN] * 100.0),
							score[LateRun.Score.STAND],
							score[LateRun.Score.SECONDS]
						]
					)
				print(line, " | mean %.1f, %d biomass" % [total, food])


func _forks(only: String) -> void:
	for def: MutationDef in MutationDefs.all():
		if not def.is_fork() or def.offset > 0.0:
			continue
		if not only.is_empty() and only != def.id:
			continue
		for side: String in [def.id, def.other_side]:
			_side(side)


func _side(side: String) -> void:
	var line: String = "%-9s" % side
	var played: PackedFloat32Array = PackedFloat32Array()
	played.resize(LateRun.Score.size())
	for dish: int in _dishes:
		var score: PackedFloat32Array = LateRun.average(
			dish, {side: 1}, BotPlayer.Style.ACTIVE, _seeds, THREADS
		)
		line += (
			" | %3d%% %4.1fs %5d"
			% [
				roundf(score[LateRun.Score.TAKEN] * 100.0),
				score[LateRun.Score.SECONDS],
				score[LateRun.Score.BIOMASS]
			]
		)
		for part: int in played.size():
			played[part] += score[part] / float(_dishes.size())
	print(line)
	var how: String = "         "
	for part: LateRun.Score in SHOWN:
		var key: String = LateRun.Score.keys()[part]
		how += " %s %.1f" % [key.to_lower(), played[part] * (100.0 if part in SHARES else 1.0)]
	print(how)
