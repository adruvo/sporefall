extends SceneTree
## Prints how bot campaigns go: runs until each dish falls, per play style and seed.
## Run: godot --headless --path . -s res://tools/balance_probe.gd [-- --runs]
## With --runs every single run is printed too.

const SEEDS: PackedInt32Array = [100, 101, 102, 103, 104, 105]


func _init() -> void:
	var all_runs: bool = OS.get_cmdline_user_args().has("--runs")
	for style: BotPlayer.Style in [
		BotPlayer.Style.PASSIVE, BotPlayer.Style.NO_PRUNE, BotPlayer.Style.ACTIVE
	]:
		var first: PackedInt32Array = PackedInt32Array()
		var second: PackedInt32Array = PackedInt32Array()
		var start: int = Time.get_ticks_msec()
		for seed_value: int in SEEDS:
			var data: Dictionary = SaveMigrations.defaults()
			var bot: CampaignBot = CampaignBot.new(seed_value, style)
			bot.play_until_consumed(data, DishDefs.DISH_AGAR, 40)
			first.append(bot.runs_played)
			if SaveProfile.top_dish(data) == DishDefs.DISH_UV and style != BotPlayer.Style.PASSIVE:
				var before: int = bot.runs_played
				bot.play_until_consumed(data, DishDefs.DISH_UV, 25)
				second.append(bot.runs_played - before)
			if all_runs:
				print("\n".join(bot.log_lines))
		var seconds: float = float(Time.get_ticks_msec() - start) / 1000.0
		print(
			(
				"%s: dish 1 in %s runs, dish 2 in %s runs, %.1f s real"
				% [BotPlayer.Style.keys()[style], first, second, seconds]
			)
		)
	quit(0)
