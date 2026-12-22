class_name MenuDish
extends Control
## The world behind the main menu: a real dish that a bot grows over and over.

const RESTART_SECONDS: float = 2.5

var _view: DishView
var _now: MenuCulture
var _next: MenuCulture
var _ticker: FixedTick = FixedTick.new(DishSim.TICKS_PER_SECOND)
var _round: int = 1
var _rest: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = DishView.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.modulate.a = 0.0
	add_child(_view)
	_view.overlay.show_ring = false
	_next = MenuCulture.new(_round)


func _exit_tree() -> void:
	_next = null


func dish_middle() -> Vector2:
	return position + _view.dish_rect().get_center()


func dish_radius() -> float:
	return _view.dish_rect().size.x * 0.5


func coverage() -> float:
	return _now.sim.grid.coverage() if _now != null else 0.0


func _process(delta: float) -> void:
	if _next != null and _rest <= 0.0 and _next.is_ready():
		_show_next()
	if _now == null:
		return
	if _now.sim.phase == DishSim.Phase.ENDED:
		if _next == null:
			_round += 1
			_rest = RESTART_SECONDS
			_next = MenuCulture.new(_round)
		_rest -= delta
		return
	if Juice.reduced_motion and _now.sim.ticks > 600:
		return
	for tick: int in _ticker.advance(delta):
		_now.step()
	_now.sim.events.clear()


func _show_next() -> void:
	var first: bool = _now == null
	_now = _next
	_next = null
	_view.sim = _now.sim
	_ticker.reset()
	if first:
		create_tween().tween_property(_view, "modulate:a", 1.0, 0.35)
