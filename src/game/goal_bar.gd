class_name GoalBar
extends Control
## Coverage of the dish as one wide bar with the marks of DishGoals on it: what this run
## reached, the best before it and how far the next mark is.

const BAR_HEIGHT: float = 26.0
const LABEL_SIZE: int = 24
## In a narrow column the first two marks stand close together.
const NARROW: float = 460.0
const NARROW_SIZE: int = 18

## 0 to 1. Animated by the summary.
var value: float = 0.0:
	set(new_value):
		value = new_value
		queue_redraw()
## Best coverage before this run.
var best: float = 0.0

var _font: Font


func _ready() -> void:
	custom_minimum_size = Vector2(0.0, 70.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeBuilder.display_font(500)


func _draw() -> void:
	var half: float = BAR_HEIGHT * 0.5
	var from: Vector2 = Vector2(half, half)
	var reach: float = size.x - BAR_HEIGHT
	draw_line(from, from + Vector2(reach, 0.0), Palette.OUTLINE, BAR_HEIGHT)
	draw_circle(from, half, Palette.OUTLINE, true, -1.0, true)
	draw_circle(from + Vector2(reach, 0.0), half, Palette.OUTLINE, true, -1.0, true)
	if best > 0.0:
		_fill(from, reach * best, Color(Palette.ACCENT, 0.28))
	if value > 0.0:
		_fill(from, reach * value, Palette.ACCENT)
	var letters: int = NARROW_SIZE if size.x < NARROW else LABEL_SIZE
	var next: float = DishGoals.next_after(maxf(best, value))
	for step: float in DishGoals.STEPS:
		var x: float = from.x + reach * step
		var done: bool = maxf(best, value) >= step
		var color: Color = Palette.TEXT_DIM
		if done:
			color = Palette.ACCENT
		elif is_equal_approx(step, next):
			color = Palette.TEXT
		var mark: Color = Palette.BACKGROUND_DEEP if value >= step else color
		draw_line(Vector2(x, 0.0), Vector2(x, BAR_HEIGHT), mark, 4.0)
		var text: String = "%d%%" % roundi(step * 100.0)
		var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		var at: Vector2 = Vector2(x - width * 0.5, BAR_HEIGHT + 8.0 + float(letters))
		draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


func _fill(from: Vector2, length: float, color: Color) -> void:
	var half: float = BAR_HEIGHT * 0.5
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(half))
	draw_style_box(box, Rect2(from - Vector2(half, half), Vector2(length + BAR_HEIGHT, BAR_HEIGHT)))
