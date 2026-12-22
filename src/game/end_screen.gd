class_name EndScreen
extends Control
## Shown the first time a dish is consumed. In the demo it is the friendly end: wishlist
## or keep growing. In the full game it opens the next dish, and after the last one it is
## the epilogue with the numbers of the whole campaign.

signal finished(next_dish: bool)

var _dish: int = 0
var _content: Control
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
	_content = PhonePage.frame(self)
	# The eaten dish is the prize: the card stays low and leaves it in the light.
	if not PhonePage.active():
		_content.size_flags_vertical = Control.SIZE_SHRINK_END
		var lift: float = get_viewport_rect().size.y * 0.27
		_content.offset_top += lift
		_content.offset_bottom += lift
	_panel = InstrumentPanel.new()
	_panel.custom_minimum_size = Vector2(1240.0, 0.0)
	_content.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	var demo: bool = not Platform.entitlements.is_full_game()
	var has_next: bool = _dish + 1 < DishDefs.DISH_COUNT
	_fill_text(column, demo, has_next)
	column.add_child(HSeparator.new())
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	if demo:
		_primary = UiOverlay.card_button(buttons, "END_WISHLIST", true)
		_primary.name = "Wishlist"
		_primary.pressed.connect(_on_wishlist)
	elif has_next:
		_primary = UiOverlay.card_button(buttons, "END_NEXT_DISH", true)
		_primary.name = "NextDish"
		_primary.pressed.connect(_finish.bind(true))
	else:
		_primary = UiOverlay.card_button(buttons, "END_CREDITS", true)
		_primary.name = "Credits"
		_primary.pressed.connect(_on_credits)
	var stay: Button = UiOverlay.card_button(buttons, "END_KEEP_GROWING", false)
	stay.name = "KeepGrowing"
	stay.pressed.connect(_finish.bind(false))
	UiOverlay.focus(_primary)
	Juice.fade_in(self, 0.25)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.3, 0.9)


func primary_button() -> Button:
	return _primary


## Opens the store page when the game has one, otherwise says that it is on its way.
static func open_store() -> void:
	if GameConfig.STORE_URL.is_empty():
		Events.toast_requested.emit("DEMO_STORE_LATER")
		return
	OS.shell_open(GameConfig.STORE_URL)


func _fill_text(column: VBoxContainer, demo: bool, has_next: bool) -> void:
	var kicker: Label = Parts.label(column, &"SectionLabel", "")
	kicker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	kicker.text = tr("END_KICKER").format({"dish": _dish + 1, "count": DishDefs.DISH_COUNT})
	if demo:
		kicker.text = tr("END_KICKER_DEMO")
	elif not has_next:
		kicker.text = tr("END_KICKER_FINAL")
	var title: Label = Parts.label(column, &"HeaderLabel", "END_TITLE_%d" % _dish)
	title.add_theme_color_override("font_color", Palette.mycelium(_dish))
	var text: Label = Parts.label(column, &"", "END_TEXT_DEMO" if demo else "END_TEXT_%d" % _dish)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(1120.0, 0.0)
	if demo or has_next:
		return
	var stats: Label = Parts.label(column, &"AccentLabel", "")
	stats.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	stats.text = tr("END_STATS").format(
		{
			"runs": Counted.text("COUNT_RUNS", SaveProfile.runs(Save.data)),
			"biomass": SaveProfile.total_biomass(Save.data),
			"mutations": Counted.text("COUNT_MUTATIONS", SaveProfile.mutation_count(Save.data))
		}
	)


func _on_wishlist() -> void:
	open_store()


func _on_credits() -> void:
	UiOverlay.open(_content, CreditsScreen.new(), self)


func _finish(next_dish: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	finished.emit(next_dish)
