class_name Vial
extends Control
## A lying glass tube with liquid in it: energy and the charge of the spore burst. The
## liquid has a moving surface and bubbles, and flashes once when the tube is full.

## Pictures per second, a slow liquid needs no more.
const RATE: float = 30.0

var value: float = 0.0
var color: Color = Palette.ACCENT

var _shown: float = 0.0
var _time: float = 0.0
var _flash: float = 0.0
var _wait: float = 1.0
var _drawn: float = -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, 34.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var before: float = _shown
	_shown = lerpf(_shown, value, minf(delta * 12.0, 1.0))
	if absf(_shown - value) < 0.003:
		_shown = value
	if _shown >= 1.0 and before < 1.0:
		_flash = 0.0 if Juice.reduced_motion else 1.0
	_flash = maxf(_flash - delta * 2.5, 0.0)
	var still: bool = Juice.reduced_motion or Juice.simple_effects
	if not still:
		_time += delta
	_wait += delta
	var due: bool = not still or absf(_shown - _drawn) > 0.002 or _flash > 0.0
	if due and _wait >= 1.0 / RATE:
		_wait = 0.0
		_drawn = _shown
		queue_redraw()


func _draw() -> void:
	var half: float = size.y * 0.5
	var from: Vector2 = Vector2(half, half)
	var to: Vector2 = Vector2(size.x - half, half)
	_tube(from, to, half, Palette.OUTLINE_BRIGHT.darkened(0.35))
	_tube(from, to, half - 2.5, Color("020708"))
	var reach: float = (size.x - half * 2.0) * clampf(_shown, 0.0, 1.0)
	if _shown > 0.01:
		var end: Vector2 = from + Vector2(reach, 0.0)
		_tube(from, end, half - 6.0, color.darkened(0.42))
		var wave: float = sin(_time * 3.0) * 1.2
		var low: Vector2 = Vector2(0.0, 2.5 + wave)
		_tube(from + low, end + low, half - 9.5, color)
		for bubble: int in 0 if Juice.simple_effects else 5:
			var share: float = fposmod(_time * 0.12 + float(bubble) * 0.23, 1.0)
			var at: Vector2 = from + Vector2(reach * share, sin(float(bubble) * 2.4 + _time) * 4.0)
			draw_circle(at, 1.6 + float(bubble % 3), Color(1.0, 1.0, 1.0, 0.4), true, -1.0, true)
	if _flash > 0.0:
		_tube(from, to, half - 4.0, Color(1.0, 1.0, 1.0, _flash * 0.6))
	for step: int in range(1, 4):
		var x: float = lerpf(from.x, to.x, float(step) / 4.0)
		draw_line(Vector2(x, 4.0), Vector2(x, 11.0), Color(Palette.TEXT, 0.35), 2.0)
	draw_line(
		from + Vector2(0.0, -half * 0.45),
		to + Vector2(0.0, -half * 0.45),
		Color(1.0, 1.0, 1.0, 0.24),
		2.5,
		true
	)


func _tube(from: Vector2, to: Vector2, radius: float, tint: Color) -> void:
	draw_line(from, to, tint, radius * 2.0)
	draw_circle(from, radius, tint, true, -1.0, true)
	draw_circle(to, radius, tint, true, -1.0, true)
