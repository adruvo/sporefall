class_name HintLine
extends Control
## One line of advice for the moment. It keeps clear of the dish and its ring: under the dish
## where there is room, otherwise in the corner beside it, broken into short lines. It is always
## solid: it slides in from under the edge and out again, and stays long enough to be read.

## The line has a new place. top is its upper edge once it is up, in this control.
signal placed(top: float)

## How far under the edge the line waits, and its distance from the edge and from the ring.
const DEPTH: float = 230.0
const EDGE: float = 28.0
const GAP: float = 18.0
const LEAST_MSEC: int = 1400
const SLIDE_SECONDS: float = 0.22
## The rim with the ring of the last stand, as a share of the radius of the dish.
const RIM: float = 1.055
## No line gets narrower than this. Where a button leaves less, the line stands above it.
const NARROWEST: float = 340.0
const LIFT: float = 96.0

## Space on the left that a button needs.
var blocked: float = 0.0:
	set(value):
		if blocked != value:
			blocked = value
			_place()

var _chip: PanelContainer
var _label: Label
var _key: String = ""
var _slide: Tween
var _down: float = DEPTH
var _shown_at: int = -10000
var _dish_at: Vector2 = Vector2.ZERO
var _dish_radius: float = 0.0


func _init() -> void:
	name = "HintLine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip = PanelContainer.new()
	_chip.theme_type_variation = &"ChipPanel"
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.visible = false
	add_child(_chip)
	_label = Label.new()
	_label.theme_type_variation = &"HintLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip.add_child(_label)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)


## Where the dish stands, in the coordinates of this control.
func set_dish(at: Vector2, radius: float) -> void:
	if at.distance_to(_dish_at) < 1.0 and absf(radius - _dish_radius) < 1.0:
		return
	_dish_at = at
	_dish_radius = radius
	_place()


func key() -> String:
	return _key


## Empty hides the line, but not before it could be read, unless at_once.
func show_key(new_key: String, at_once: bool = false) -> void:
	if new_key == _key:
		return
	var now: int = Time.get_ticks_msec()
	if new_key.is_empty() and not at_once and now - _shown_at < LEAST_MSEC:
		return
	var was_up: bool = not _key.is_empty()
	_key = new_key
	if new_key.is_empty():
		_move(false)
		return
	_shown_at = now
	_label.text = new_key
	_place()
	if not was_up:
		_move(true)


## The rectangle of the line once it is up.
func box() -> Rect2:
	return Rect2(_chip.position - Vector2(0.0, _down), _chip.size)


func _move(up: bool) -> void:
	if _slide != null:
		_slide.kill()
	if up:
		_chip.visible = true
	if Juice.reduced_motion:
		_set_down(0.0 if up else DEPTH)
		_chip.visible = up
		return
	_slide = create_tween()
	_slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if up else Tween.EASE_IN)
	_slide.tween_method(_set_down, _down, 0.0 if up else DEPTH, SLIDE_SECONDS)
	if not up:
		_slide.tween_callback(_chip.hide)


func _set_down(down: float) -> void:
	_chip.position.y += down - _down
	_down = down


func _place() -> void:
	if _key.is_empty() or not is_inside_tree() or size.y <= 0.0:
		return
	var rim: float = _dish_radius * RIM
	_fit(INF)
	var under: float = size.y - (_dish_at.y + rim)
	if _dish_radius <= 0.0 or under >= _chip.size.y + 14.0:
		_chip.position.x = (_dish_at.x if _dish_radius > 0.0 else size.x * 0.5) - _chip.size.x * 0.5
		_chip.position.x = clampf(_chip.position.x, EDGE, maxf(size.x - _chip.size.x - EDGE, EDGE))
		_chip.position.y = size.y - _chip.size.y - minf(EDGE, maxf(under - _chip.size.y, 8.0) * 0.5)
	else:
		_place_in_corner(rim)
	placed.emit(_chip.position.y)
	_chip.position.y += _down


## The corner gets narrower the higher the line stands, so it is measured again for its height.
func _place_in_corner(rim: float) -> void:
	var left: float = maxf(blocked, EDGE + 12.0)
	var foot: float = size.y - EDGE
	if blocked > 0.0 and _corner_end(foot - _chip.size.y * 3.0, rim) - left < NARROWEST:
		left = EDGE + 12.0
		foot -= LIFT
	var tall: float = _chip.size.y
	for attempt: int in 4:
		_fit(maxf(_corner_end(foot - tall, rim) - left, NARROWEST))
		if _chip.size.y <= tall:
			break
		tall = _chip.size.y
	_chip.position = Vector2(left, foot - _chip.size.y)


## How far to the right a box with this upper edge may reach before it touches the rim.
func _corner_end(top: float, rim: float) -> float:
	var below: float = maxf(top - _dish_at.y, 0.0)
	return _dish_at.x - sqrt(maxf(rim * rim - below * below, 0.0)) - GAP


## Breaks the text so that the line is no wider than room, in lines of about the same length.
func _fit(room: float) -> void:
	var font: Font = _label.get_theme_font("font")
	var font_size: int = _label.get_theme_font_size("font_size")
	var pad: float = _chip.get_theme_stylebox("panel").get_minimum_size().x
	var text: String = tr(_key)
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var most: float = room - pad
	if wide <= most:
		_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_label.custom_minimum_size = Vector2(ceilf(wide) + 2.0, 0.0)
	else:
		var lines: int = ceili(wide / most)
		var even: float = minf(wide / float(lines) * 1.16 + 20.0, most)
		var tall: float = (
			font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, even, font_size).y
		)
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.custom_minimum_size = Vector2(even, tall)
	_chip.reset_size()
	_chip.size = _chip.get_combined_minimum_size()
