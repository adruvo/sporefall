class_name Dial
extends Control
## A round gauge: a scale behind glass, an arc for the value, marks to reach and a large
## number in the middle.

const START: float = PI * 0.75
const SWEEP: float = PI * 1.5
const FINEST: float = 0.0015
## Widest number, as a share of the radius.
const WIDEST: float = 1.08

## 0 to 1.
var value: float = 0.0:
	set(new_value):
		# Less than half a pixel on the scale is not worth a new picture.
		if absf(value - new_value) > FINEST or (new_value != value and new_value in [0.0, 1.0]):
			value = new_value
			_hand.queue_redraw()
var text: String = "":
	set(new_text):
		if text != new_text:
			text = new_text
			_hand.queue_redraw()
var color: Color = Palette.ACCENT:
	set(new_color):
		if color != new_color:
			color = new_color
			_hand.queue_redraw()
## Marks on the scale, and the one that is next.
var marks: PackedFloat32Array = PackedFloat32Array()
var next_mark: float = -1.0:
	set(new_mark):
		next_mark = new_mark
		_hand.queue_redraw()

var _font: Font
## Everything that moves. The face below it is drawn once.
var _hand: Control = Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand.draw.connect(_draw_hand)
	add_child(_hand)


func _ready() -> void:
	_font = ThemeBuilder.display_font(700)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 3.0
	SoftBrush.disc(self, middle + Vector2(0.0, 3.0), radius, Color(0.0, 0.0, 0.0, 0.5))
	SoftBrush.disc(self, middle, radius, Palette.OUTLINE.darkened(0.1))
	SoftBrush.disc(self, middle, radius - 5.0, Color("03090b"))
	draw_arc(middle, radius - 2.0, PI * 1.05, PI * 1.7, 32, Color(Palette.TEXT, 0.4), 2.0, true)
	var track: float = radius * 0.8
	var width: float = radius * 0.13
	draw_arc(middle, track, START, START + SWEEP, 64, Color(Palette.OUTLINE, 0.55), width, true)
	for tick: int in 21:
		var out: Vector2 = Vector2.RIGHT.rotated(START + SWEEP * float(tick) / 20.0)
		var long: float = 0.62 if tick % 5 == 0 else 0.67
		SoftBrush.line(
			self,
			middle + out * radius * long,
			middle + out * radius * 0.7,
			Color(Palette.TEXT_DIM, 0.45),
			1.5
		)


func _draw_hand() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 3.0
	var track: float = radius * 0.8
	var width: float = radius * 0.13
	if value > 0.002:
		var end: float = START + SWEEP * clampf(value, 0.0, 1.0)
		_hand.draw_arc(middle, track, START, end, 64, Color(color, 0.22), width * 2.2, true)
		_hand.draw_arc(middle, track, START, end, 64, color, width, true)
		var tip: Vector2 = middle + Vector2.RIGHT.rotated(end) * track
		SoftBrush.disc(_hand, tip, width * 0.72, color.lightened(0.55))
	for mark: float in marks:
		var out: Vector2 = Vector2.RIGHT.rotated(START + SWEEP * mark)
		var is_next: bool = is_equal_approx(mark, next_mark)
		var ink: Color = Color.WHITE if is_next else Color(Palette.TEXT_DIM, 0.8)
		var from: float = 0.68 if is_next else 0.74
		SoftBrush.line(
			_hand,
			middle + out * radius * from,
			middle + out * radius * 0.92,
			ink,
			4.0 if is_next else 2.0
		)
	_draw_number(middle, radius)
	# The glass over the scale.
	_hand.draw_arc(
		middle, radius * 0.52, PI * 1.12, PI * 1.55, 24, Color(1, 1, 1, 0.05), radius * 0.16
	)


func _draw_number(middle: Vector2, radius: float) -> void:
	if text.is_empty():
		return
	var font_size: int = int(radius * 0.62)
	# The number stays inside the scale, however many digits it has.
	while font_size > 12 and _width(font_size) > radius * WIDEST:
		font_size -= 1
	var extent: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at: Vector2 = middle + Vector2(-extent.x * 0.5, float(font_size) * 0.36)
	_hand.draw_string(
		_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color.lightened(0.25)
	)


func _width(font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
