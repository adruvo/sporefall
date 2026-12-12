extends SceneTree
## Prints how a bot campaign goes: coverage and income per run, when dish 1 falls.
## Run: godot --headless --path . -s res://tools/balance_probe.gd

const SEEDS: PackedInt32Array = [1, 2, 3]


func _init() -> void:
	for seed_value: int in SEEDS:
		var data: Dictionary = SaveMigrations.defaults()
		var bot: CampaignBot = CampaignBot.new(seed_value)
		var start: int = Time.get_ticks_msec()
		var done: bool = bot.play_until_consumed(data, 0, 40)
		SaveProfile.set_current_dish(data, 1)
		for run: int in 8:
			bot.play_run(data)
			bot.spend(data)
		var seconds: float = float(Time.get_ticks_msec() - start) / 1000.0
		for line: String in bot.log_lines:
			print(line)
		print(
			(
				"seed %d: consumed=%s after %d runs, %d levels owned, %.1f s real"
				% [seed_value, done, bot.runs_played, SaveProfile.mutation_count(data), seconds]
			)
		)
	quit(0)
