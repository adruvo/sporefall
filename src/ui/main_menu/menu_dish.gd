class_name MenuDish
extends Control
## The world behind the main menu: a real dish that a bot grows over and over.

const RESTART_SECONDS: float = 2.5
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

var _view: DishView
var _sim: DishSim
var _bot: BotPlayer
var _ticker: FixedTick = FixedTick.new(DishSim.TICKS_PER_SECOND)
var _round: int = 0
var _rest: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = DishView.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_view.overlay.show_ring = false
	_restart()


func dish_middle() -> Vector2:
	return position + _view.dish_rect().get_center()


func dish_radius() -> float:
	return _view.dish_rect().size.x * 0.5


func coverage() -> float:
	return _sim.grid.coverage()


func _process(delta: float) -> void:
	if _sim.phase == DishSim.Phase.ENDED:
		_rest += delta
		if _rest >= RESTART_SECONDS:
			_restart()
		return
	if Juice.reduced_motion and _sim.ticks > 600:
		return
	for tick: int in _ticker.advance(delta):
		_bot.act(_sim)
		_sim.step()
	_sim.events.clear()


func _restart() -> void:
	_round += 1
	_rest = 0.0
	var params: RunParams = MutationRules.params(SHOWCASE_LEVELS)
	_sim = DishSim.new(DishDefs.spec(DishDefs.DISH_AGAR, 3), params, SimRng.new(4100 + _round))
	_bot = BotPlayer.new(SimRng.new(77 + _round))
	_view.sim = _sim
	_ticker.reset()
	# Skip the empty first seconds so the menu never shows a bare dish.
	for tick: int in 240:
		_bot.act(_sim)
		_sim.step()
	_sim.events.clear()
