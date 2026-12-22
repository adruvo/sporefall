class_name MenuCulture
extends RefCounted
## The run that grows behind the menu. Its first seconds are played on another thread, so
## neither the start of the game nor the next round of the menu holds a frame up.

const SHOWCASE_LEVELS: Dictionary[String, int] = {
	"vigor": 3,
	"pace": 2,
	"dense": 3,
	"tips": 3,
	"mat": 1,
	"sprout": 2,
	"chain": 1,
	"burst": 2,
	"jump": 1,
	"enzymes": 3,
	"time": 2,
}
## Skips the empty first seconds, the menu never shows a bare dish.
const HEAD_START: int = 240

var sim: DishSim
var bot: BotPlayer

var _task: int = -1
var _round: int = 0


func _init(round_number: int) -> void:
	_round = round_number
	_task = WorkerThreadPool.add_task(_play_ahead, true, "Menu dish")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


## True once the run may be shown and stepped. The sim must not be touched before.
func is_ready() -> bool:
	if _task < 0:
		return true
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	return true


func step() -> void:
	bot.act(sim)
	sim.step()


func _play_ahead() -> void:
	var params: RunParams = MutationRules.params(SHOWCASE_LEVELS)
	var rng: SimRng = SimRng.new(4100 + _round)
	sim = DishSim.new(DishDefs.spec(DishDefs.DISH_AGAR, 2), params, rng)
	bot = BotPlayer.new(SimRng.new(77 + _round))
	for tick: int in HEAD_START:
		step()
	sim.events.clear()
