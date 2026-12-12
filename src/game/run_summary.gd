class_name RunSummary
extends Control
## What a run brought in: coverage, biomass, chain, rivals, with record badges. Leads to
## the mutation web or straight into the next run.

signal mutations_requested
signal again_requested

var _result: RunResult
var _beaten: PackedStringArray = PackedStringArray()
var _content: CenterContainer
var _panel: PanelContainer
var _mutations: Button
var _biomass_value: Label
var _done: bool = false


static func create(result: RunResult, beaten: PackedStringArray) -> RunSummary:
	var summary: RunSummary = RunSummary.new()
	summary._result = result
	summary._beaten = beaten
	return summary


func _ready() -> void:
	name = "RunSummary"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = CenterContainer.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(820.0, 0.0)
	_content.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	var kicker: Label = Label.new()
	kicker.theme_type_variation = &"SectionLabel"
	kicker.text = DishDefs.name_key(_result.dish)
	kicker.uppercase = true
	column.add_child(kicker)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "SUMMARY_TITLE_CONSUMED" if _result.consumed else "SUMMARY_TITLE"
	if _result.consumed:
		title.add_theme_color_override("font_color", Palette.ACCENT)
	column.add_child(title)
	_row(column, "SUMMARY_COVERAGE", "%d%%" % floori(_result.coverage * 100.0), "coverage")
	_biomass_value = _row(column, "SUMMARY_BIOMASS", "+0", "biomass")
	_biomass_value.add_theme_color_override("font_color", Palette.nutrient())
	_row(column, "SUMMARY_CHAIN", "x%d" % _result.best_chain, "chain")
	_row(column, "SUMMARY_KILLS", str(_result.colonies_killed), "kills")
	var bank: Label = Label.new()
	bank.theme_type_variation = &"DimLabel"
	bank.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	bank.text = tr("HUD_BANK").format({"bank": SaveProfile.biomass(Save.data)})
	bank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(bank)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	_mutations = _button(buttons, "SUMMARY_MUTATIONS", true)
	_mutations.name = "Mutations"
	_mutations.pressed.connect(_finish.bind(true))
	var again: Button = _button(buttons, "SUMMARY_AGAIN", false)
	again.name = "Again"
	again.pressed.connect(_finish.bind(false))
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept"], ["HINT_SELECT"])
	column.add_child(hints)
	UiOverlay.focus(_mutations)
	Juice.fade_in(self, 0.2)
	_count_up()
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.25, 0.92)


func primary_button() -> Button:
	return _mutations


func _count_up() -> void:
	if Juice.reduced_motion or _result.earned <= 0:
		_set_biomass(float(_result.earned))
		return
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(0.25)
	tween.tween_method(_set_biomass, 0.0, float(_result.earned), 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_callback(Audio.play_sfx.bind(&"buy"))


func _set_biomass(value: float) -> void:
	_biomass_value.text = "+%d" % roundi(value)


func _row(parent: Control, caption: String, value: String, record: String) -> Label:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	panel.add_child(row)
	var label: Label = Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if _beaten.has(record):
		var badge: PanelContainer = PanelContainer.new()
		badge.theme_type_variation = &"BadgePanel"
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_label: Label = Label.new()
		badge_label.theme_type_variation = &"SectionLabel"
		badge_label.text = "SUMMARY_RECORD"
		badge.add_child(badge_label)
		row.add_child(badge)
	var number: Label = Label.new()
	number.theme_type_variation = &"ValueLabel"
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text = value
	number.custom_minimum_size = Vector2(170.0, 0.0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	return number


func _button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 80.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button


func _finish(to_mutations: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	if to_mutations:
		mutations_requested.emit()
	else:
		again_requested.emit()
