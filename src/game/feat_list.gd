class_name FeatList
extends Control
## The three challenges of the dish with a mark for each: a ring that fills with the count
## and turns into a tick. Drawn, so it takes one draw pass and never moves the panel.

const ROW: float = 36.0

var _texts: PackedStringArray = PackedStringArray()
var _needed: PackedInt32Array = PackedInt32Array()
var _have: PackedInt32Array = PackedInt32Array()
## Bits of the challenges that were paid in an earlier run.
var _paid: int = 0
var _dish: int = 0
var _flash: PackedFloat32Array = PackedFloat32Array()
var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, ROW * float(Feats.PER_DISH))
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _ready() -> void:
	_font = get_theme_font("font", "Label")
	set_process(false)


func set_dish(dish: int, paid: int) -> void:
	_dish = dish
	_paid = paid
	_texts.clear()
	_needed.clear()
	_have.clear()
	_flash.clear()
	for index: int in Feats.PER_DISH:
		_texts.append(tr(Feats.text_key(Feats.kind(dish, index))))
		_needed.append(Feats.needed(dish, index))
		_have.append(0)
		_flash.append(0.0)
	queue_redraw()


## Takes the counts of the run. True when a challenge was met just now for the first time.
func refresh(sim: DishSim) -> bool:
	var met: bool = false
	for index: int in _have.size():
		var now: int = Feats.progress(sim, index)
		if now == _have[index]:
			continue
		_have[index] = now
		_flash[index] = 1.0
		set_process(true)
		queue_redraw()
		if now >= _needed[index] and _paid & (1 << index) == 0:
			met = true
	return met


func _process(delta: float) -> void:
	var alive: bool = false
	for index: int in _flash.size():
		_flash[index] = maxf(_flash[index] - delta * 1.8, 0.0)
		alive = alive or _flash[index] > 0.0
	queue_redraw()
	set_process(alive)


func _draw() -> void:
	for index: int in _texts.size():
		_draw_row(index, ROW * (float(index) + 0.5))


func _draw_row(index: int, y: float) -> void:
	var have: int = _have[index]
	var needed: int = _needed[index]
	var done: bool = have >= needed or _paid & (1 << index) != 0
	var color: Color = Palette.mycelium(_dish)
	var at: Vector2 = Vector2(14.0, y)
	var radius: float = 10.0 + 4.0 * _flash[index]
	if done:
		draw_circle(at, radius, color, true, -1.0, true)
		var tick: PackedVector2Array = PackedVector2Array(
			[at + Vector2(-5.0, 0.0), at + Vector2(-1.5, 4.0), at + Vector2(5.5, -4.5)]
		)
		draw_polyline(tick, Palette.BACKGROUND_DEEP, 3.0, true)
	else:
		draw_arc(at, radius, 0.0, TAU, 28, Palette.OUTLINE_BRIGHT, 3.0, true)
		if have > 0:
			var end: float = -PI * 0.5 + TAU * float(have) / float(needed)
			draw_arc(at, radius, -PI * 0.5, end, 28, color, 5.0, true)
	var ink: Color = Palette.TEXT_DIM if done else Palette.TEXT
	var base: float = y + 8.0
	var count: String = "%d/%d" % [maxi(have, needed if done else 0), needed]
	var width: float = _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var room: float = size.x - 36.0 - width - 10.0
	draw_string(_font, Vector2(36.0, base), _texts[index], HORIZONTAL_ALIGNMENT_LEFT, room, 24, ink)
	draw_string(
		_font,
		Vector2(size.x - width, base),
		count,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		24,
		color if have > 0 or done else Palette.TEXT_DIM
	)
