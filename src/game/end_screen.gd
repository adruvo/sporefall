class_name EndScreen
extends Control
## Shown the first time a dish is consumed. In the demo it is the friendly end: wishlist
## or keep growing. In the full game it opens the next dish.

signal finished(next_dish: bool)

var _dish: int = 0
var _content: CenterContainer
var _panel: PanelContainer
var _primary: Button
var _done: bool = false


static func create(dish: int) -> EndScreen:
	var screen: EndScreen = EndScreen.new()
	screen._dish = dish
	return screen


func _ready() -> void:
	name = "EndScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SaveProfile.set_ending_seen(Save.data)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = CenterContainer.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(900.0, 0.0)
	_content.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	_panel.add_child(column)
	var demo: bool = not Platform.entitlements.is_full_game()
	var has_next: bool = _dish + 1 < DishDefs.DISH_COUNT
	var kicker: Label = Label.new()
	kicker.theme_type_variation = &"SectionLabel"
	kicker.text = "END_KICKER_DEMO" if demo else "END_KICKER"
	column.add_child(kicker)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "END_TITLE_UV" if _dish == DishDefs.DISH_UV else "END_TITLE"
	title.add_theme_color_override("font_color", Palette.ACCENT)
	column.add_child(title)
	var text: Label = Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(780.0, 0.0)
	if demo:
		text.text = "END_TEXT_DEMO"
	else:
		text.text = "END_TEXT_NEXT" if has_next else "END_TEXT_UV"
	column.add_child(text)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	if demo:
		_primary = _button(buttons, "END_WISHLIST", true)
		_primary.name = "Wishlist"
		_primary.pressed.connect(_on_wishlist)
	elif has_next:
		_primary = _button(buttons, "END_NEXT_DISH", true)
		_primary.name = "NextDish"
		_primary.pressed.connect(_finish.bind(true))
	var stay: Button = _button(buttons, "END_KEEP_GROWING", _primary == null)
	stay.name = "KeepGrowing"
	stay.pressed.connect(_finish.bind(false))
	if _primary == null:
		_primary = stay
	UiOverlay.focus(_primary)
	Juice.fade_in(self, 0.25)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.3, 0.9)


func primary_button() -> Button:
	return _primary


func _button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 80.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button


## No store call in the slice: the page link is set in GameConfig when the page exists.
func _on_wishlist() -> void:
	if GameConfig.STORE_URL.is_empty():
		Events.toast_requested.emit("TOAST_STORE_SOON")
		return
	OS.shell_open(GameConfig.STORE_URL)


func _finish(next_dish: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	finished.emit(next_dish)
