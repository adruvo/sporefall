extends Node
## The hand of frame_log.gd: a bot that plays the running game. A file of its own, because
## whatever frame_log.gd names is loaded before the first picture and would be measured.

var _bot: BotPlayer = BotPlayer.new(SimRng.new(5))
var _tick: int = -1


func _process(_delta: float) -> void:
	var game: Game = get_tree().current_scene as Game
	if game == null:
		return
	var sim: DishSim = game.sim()
	var waits: bool = sim.phase == DishSim.Phase.READY
	if waits or (sim.phase == DishSim.Phase.RUNNING and sim.ticks != _tick):
		_tick = sim.ticks
		_bot.act(sim)
