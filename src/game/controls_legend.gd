class_name ControlsLegend
extends VBoxContainer
## The gestures of the game in the corner, for the device in use: hold, tap and swipe for
## a pointer, the bound keys or buttons for the rest. Shows only what was taught already.

const ROWS: PackedStringArray = ["HINT_PULL", "HINT_SPORES", "HINT_CUT"]
const GESTURES: PackedStringArray = ["GESTURE_HOLD", "GESTURE_TAP", "GESTURE_SWIPE"]

var _shown: int = 0
var _keys: bool = false


func _ready() -> void:
	name = "Controls"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	Events.input_device_changed.connect(func(_device: int) -> void: _rebuild())
	_rebuild()


## taught: how many of the three gestures the player knows. with_keys: the dish is played
## with keys or a gamepad instead of a pointer.
func show_rows(taught: int, with_keys: bool) -> void:
	if taught == _shown and with_keys == _keys:
		return
	_shown = taught
	_keys = with_keys
	if is_inside_tree():
		_rebuild()


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for index: int in mini(_shown, ROWS.size()):
		_add_row(_glyph(index), ROWS[index])


func _glyph(index: int) -> String:
	var gesture: String = tr(GESTURES[index])
	if not _keys:
		return gesture
	if index == 2:
		return InputHints.glyph(&"action_secondary")
	return "%s %s" % [gesture, InputHints.glyph(&"action_primary")]


func _add_row(glyph: String, caption: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	row.add_child(HintBar.keycap(glyph))
	var label: Label = Label.new()
	label.theme_type_variation = &"DimLabel"
	label.text = caption
	row.add_child(label)
	add_child(row)
