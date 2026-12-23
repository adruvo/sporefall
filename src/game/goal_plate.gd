class_name GoalPlate
extends Control
## The goal as an engraved plate under the dials: a flag, the next mark and a bar that fills
## toward it. While a strain stands it turns into the warning that the dish cannot fall yet.

const HEIGHT: float = 62.0

## Share of the way from the last mark to the next, 0 to 1.
var share: float = 0.0:
	set(value):
		if absf(share - value) > 0.004:
			share = value
			queue_redraw()
var text: String = "":
	set(value):
		if text != value:
			text = value
			queue_redraw()
var alarm: bool = false:
	set(value):
		if alarm != value:
			alarm = value
			queue_redraw()
var color: Color = Palette.ACCENT
## The last stand: the plate counts the seconds that are still to hold.
var stand: bool = false:
	set(value):
		if stand != value:
			stand = value
			queue_redraw()

## The ring of the last stand runs back: too much ground is lost.
var lost: bool = false:
	set(value):
		if lost != value:
			lost = value
			queue_redraw()

var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, HEIGHT)


func _ready() -> void:
	_font = ThemeBuilder.display_font(500)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _draw() -> void:
	var ink: Color = Palette.rival() if alarm else color
	if stand and not alarm:
		ink = Palette.negative() if lost else Palette.nutrient()
	var room: Rect2 = Rect2(Vector2.ZERO, size)
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = Color("03090b")
	plate.set_corner_radius_all(12)
	plate.set_border_width_all(2)
	plate.border_color = Color(ink, 0.85) if alarm or stand else Palette.OUTLINE
	draw_style_box(plate, room)
	var bar: Rect2 = Rect2(14.0, size.y - 15.0, size.x - 28.0, 6.0)
	draw_rect(bar, Color(Palette.OUTLINE, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), 6.0)), ink)
	var at: Vector2 = Vector2(24.0, 11.0)
	if alarm:
		var peak: PackedVector2Array = PackedVector2Array(
			[at + Vector2(10.0, 0.0), at + Vector2(22.0, 24.0), at + Vector2(-2.0, 24.0)]
		)
		draw_colored_polygon(peak, ink)
		draw_line(at + Vector2(10, 8), at + Vector2(10, 16), Color.BLACK, 3.0)
		draw_circle(at + Vector2(10, 20), 1.8, Color.BLACK)
	else:
		draw_line(at, at + Vector2(0.0, 27.0), Palette.TEXT, 3.0, true)
		draw_colored_polygon(
			PackedVector2Array([at + Vector2(1, 0), at + Vector2(22, 7), at + Vector2(1, 14)]), ink
		)
	var font_size: int = 26
	var width: float = size.x - 74.0
	while font_size > 15:
		if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			break
		font_size -= 1
	var base: Vector2 = Vector2(58.0, 24.0 + float(font_size) * 0.36)
	draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink.lightened(0.35))
