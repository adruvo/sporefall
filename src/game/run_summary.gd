class_name RunSummary
extends Control
## What a run brought in and what is close: the coverage against the marks of the dish, the
## biomass and the next mutation it can pay. Leads to the mutation web or the next run.

signal mutations_requested
signal again_requested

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
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = PhonePage.frame(self)
	_panel = InstrumentPanel.new()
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
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = _title_text()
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
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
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
	Juice.fade_in(self, 0.2)
	_count_up()
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.25, 0.92)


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


func _finish(to_mutations: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	if to_mutations:
		mutations_requested.emit()
	else:
		again_requested.emit()
