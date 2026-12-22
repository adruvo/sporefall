extends SceneTree
## Late runs: a colony with every mutation of its dish on the hardest tier, played by every
## style, and both sides of every fork against each other.
##   godot --headless --path . -s res://tools/late_probe.gd -- --seeds=12            styles
##   ... -- --forks --seeds=24                                                        forks
## Prints how often the dish fell, after how many seconds, and the mean coverage.

const THREADS: int = 4

var _seeds: int = 12


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: String = DevTools.argument(arguments, "--seeds")
	if not wanted.is_empty():
		_seeds = wanted.to_int()
	if arguments.has("--forks"):
		_forks()
	else:
		var only: String = DevTools.argument(arguments, "--style")
		for style: BotPlayer.Style in BotPlayer.Style.values():
			if not only.is_empty() and not only.split(",").has(str(style)):
				continue
			var line: String = "%-9s" % BotPlayer.Style.keys()[style]
			for dish: int in DishDefs.DISH_COUNT:
				line += _cell(LateRun.average(dish, {}, style, _seeds, THREADS))
			print(line)
	quit(0)


func _forks() -> void:
	for def: MutationDef in MutationDefs.all():
		if not def.is_fork() or def.offset > 0.0:
			continue
		# The first sides are what every other fork is measured with, one row is enough.
		var sides: PackedStringArray = [def.other_side]
		if def.id == "runner":
			sides = [def.id, def.other_side]
		for side: String in sides:
			var line: String = "%-9s" % side
			for dish: int in DishDefs.DISH_COUNT:
				var wish: Dictionary[String, int] = {side: 1}
				line += _cell(LateRun.average(dish, wish, BotPlayer.Style.ACTIVE, _seeds, THREADS))
			print(line)


func _cell(score: Vector4) -> String:
	return " | %3d%% %4.1fs %3d%% %5d" % [score.x * 100.0, score.y, score.z * 100.0, score.w]
