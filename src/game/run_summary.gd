class_name RunSummary
extends Control
## What a run brought in and what is close: the coverage against the marks of the dish, the
## biomass and the next mutation it can pay. Leads to the mutation web or the next run. A
## narrow column at the side, where the readouts were: the dish is the picture, eaten or not.

signal mutations_requested
signal again_requested

const WIDTH: float = 400.0
const PHONE_WIDTH: float = 460.0
const NUMBER_WIDTH: float = 104.0
const TITLE_SIZE: int = 38
const CAPTION_SIZE: int = 24
const RECORD_SIZE: int = 18

var _result: RunResult
var _beaten: PackedStringArray = PackedStringArray()
var _content: Container
var _panel: PanelContainer
var _primary: Button
var _bar: GoalBar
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
	mouse_filter = Control.MOUSE_FILTER_STOP
	_content = _side_page()
	_panel = InstrumentPanel.new()
	_panel.custom_minimum_size = Vector2(PHONE_WIDTH if PhonePage.active() else WIDTH, 0.0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var kicker: Label = Label.new()
	kicker.theme_type_variation = &"SectionLabel"
	kicker.text = DishDefs.name_key(_result.dish)
	kicker.uppercase = true
	column.add_child(kicker)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = _title_text()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	if _result.consumed or _result.goal_reached > 0.0:
		title.add_theme_color_override("font_color", Palette.ACCENT)
	column.add_child(title)
	_bar = GoalBar.new()
	_bar.best = _result.best_before
	column.add_child(_bar)
	_line(column, _goal_text(), Palette.TEXT)
	_biomass_value = _row(column, "SUMMARY_BIOMASS", "+0", "biomass")
	_biomass_value.add_theme_color_override("font_color", Palette.nutrient())
	if _result.time_bonus > 0:
		var spare: Label = _row(column, "SUMMARY_SPARE", "+%d" % _result.time_bonus, "")
		spare.add_theme_color_override("font_color", Palette.nutrient())
	if _result.goal_reward > 0:
		var reward: Label = _row(column, "SUMMARY_REWARD", "+%d" % _result.goal_reward, "")
		reward.add_theme_color_override("font_color", Palette.nutrient())
	if _result.feat_reward > 0:
		var prize: Label = _row(column, "SUMMARY_FEATS", "+%d" % _result.feat_reward, "")
		prize.add_theme_color_override("font_color", Palette.nutrient())
	if _result.best_chain >= 3:
		_row(column, "SUMMARY_CHAIN", "x%d" % _result.best_chain, "chain")
	if _result.colonies_killed > 0:
		_row(column, "SUMMARY_KILLS", str(_result.colonies_killed), "kills")
	var missing: int = _missing_biomass()
	if missing > 0:
		_line(column, Counted.text("SUMMARY_MISSING", missing), Palette.TEXT_DIM)
	column.add_child(HSeparator.new())
	var buttons: VBoxContainer = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	# The green button is the useful one: shopping when something can be bought.
	var mutations: Button = UiOverlay.card_button(buttons, "SUMMARY_MUTATIONS", missing <= 0)
	mutations.name = "Mutations"
	mutations.pressed.connect(_finish.bind(true))
	var again: Button = UiOverlay.card_button(buttons, "SUMMARY_AGAIN", missing > 0)
	again.name = "Again"
	again.pressed.connect(_finish.bind(false))
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept"], ["HINT_SELECT"])
	column.add_child(hints)
	_primary = mutations if missing <= 0 else again
	UiOverlay.focus(_primary)
	Juice.fade_in(self, 0.25)
	_count_up()


## The right side of the screen: where the dials of the run were on a desktop, the free room
## beside the dish on a phone.
func _side_page() -> Container:
	if PhonePage.active():
		var page: Container = PhonePage.frame(self, true)
		page.add_theme_constant_override("margin_right", 10)
		return page
	var side: MarginContainer = MarginContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for margin: String in ["margin_right", "margin_top", "margin_bottom"]:
		side.add_theme_constant_override(margin, int(GameHud.EDGE))
	SafeArea.keep(side)
	add_child(side)
	return side


func primary_button() -> Button:
	return _primary


func _title_text() -> String:
	if _result.consumed:
		return tr("SUMMARY_TITLE_CONSUMED")
	if _result.goal_reached > 0.0:
		return tr("SUMMARY_TITLE_GOAL").format({"goal": roundi(_result.goal_reached * 100.0)})
	return tr("SUMMARY_TITLE")


func _goal_text() -> String:
	var covered: int = floori(_result.coverage * 100.0)
	if _result.consumed:
		return tr("SUMMARY_COVERED").format({"covered": covered})
	if _result.held_of > 0:
		return tr("SUMMARY_HELD").format({"held": _result.held, "all": _result.held_of})
	var next: int = roundi(
		DishGoals.next_after(maxf(_result.best_before, _result.coverage)) * 100.0
	)
	return tr("SUMMARY_NEXT_GOAL").format(
		{"covered": covered, "missing": next - covered, "goal": next}
	)


## Biomass that the cheapest next mutation still needs, 0 when one can be bought now.
func _missing_biomass() -> int:
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	var top: int = 0
	if Platform.entitlements.is_full_game():
		top = SaveProfile.top_dish(Save.data)
	var def: MutationDef = MutationRules.cheapest(levels, top)
	if def == null:
		return 0
	var cost: int = MutationRules.cost_of(def, MutationRules.level_of(levels, def.id))
	return maxi(cost - SaveProfile.biomass(Save.data), 0)


func _line(parent: Control, text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _count_up() -> void:
	if Juice.reduced_motion:
		_set_biomass(float(_result.earned - _result.time_bonus))
		_bar.value = _result.coverage
		return
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(0.25)
	tween.tween_method(_set_biomass, 0.0, float(_result.earned - _result.time_bonus), 0.9).set_ease(
		Tween.EASE_OUT
	)
	tween.parallel().tween_property(_bar, "value", _result.coverage, 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_callback(Audio.play_sfx.bind(&"buy"))


func _set_biomass(value: float) -> void:
	_biomass_value.text = "+%d" % roundi(value)


func _row(parent: Control, caption: String, value: String, record: String) -> Label:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	panel.add_child(row)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", -4)
	row.add_child(words)
	var label: Label = Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", CAPTION_SIZE)
	words.add_child(label)
	if _beaten.has(record):
		var badge: Label = Label.new()
		badge.theme_type_variation = &"SectionLabel"
		badge.text = "SUMMARY_RECORD"
		badge.add_theme_font_size_override("font_size", RECORD_SIZE)
		words.add_child(badge)
	var number: Label = Label.new()
	number.theme_type_variation = &"ValueLabel"
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.text = value
	number.custom_minimum_size = Vector2(NUMBER_WIDTH, 0.0)
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	return number


func _finish(to_mutations: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	if to_mutations:
		mutations_requested.emit()
	else:
		again_requested.emit()
