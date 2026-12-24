class_name GameHud
extends Control
## Heads-up display of a run: biomass, chain, clock, coverage, energy, burst, hints.
## Shows what it is told; knows no rules.

signal pause_pressed
signal mutations_pressed
signal dish_step_pressed(direction: int)

const LEGEND_RUNS_PHONE: int = 6
const LEGEND_RUNS: int = 12
const PANEL_WIDTH: float = 400.0
const PHONE_SCALE: float = 1.3
const EDGE: float = 40.0
## How far under the edge the hint waits, and how long one stays at least.
const HINT_DEPTH: float = 110.0
const HINT_GAP: float = 4.0
const HINT_LEAST_MSEC: int = 1400

var _dish_label: Label
var _run_label: Label
var _news: Label
var _biomass: Label
var _bank: Label
var _chain: Label
var _time: Dial
var _coverage: Dial
var _goal: GoalPlate
var _feats: FeatList
var _goal_text: String = ""
var _goal_from: float = 0.0
var _goal_to: float = 0.9
var _feat_box: Control
var _has_feats: bool = false
var _energy: Control
var _burst: Control
var _legend: ControlsLegend
var _legend_chip: PanelContainer
var _panels: Array[PanelContainer] = []
var _energy_bar: Vial
var _burst_bar: Vial
var _hint_chip: PanelContainer
var _hint: Label
var _banner: Label
var _mutations: Button
var _pause: Button
var _dish_row: HBoxContainer
## Text key and action of the buttons that a gamepad reaches by a button of its own.
var _glyph_buttons: Dictionary[Button, Array] = {}
var _shown_biomass: int = -1
var _shown_seconds: int = -1
var _shown_percent: int = -1
var _shown_chain: int = 0
var _hint_key: String = ""
var _first_run: bool = false
var _taught: int = 0
var _run_number: int = 1
var _shown_bank: int = -1
var _counted_at: int = -1000
var _stand_card: VBoxContainer
var _stand_name: Label
var _hint_dock: CenterContainer
var _hint_slide: Tween
var _hinted_at: int = -10000


func _ready() -> void:
	name = "Hud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_left()
	_build_right()
	_build_bottom()
	_banner = Label.new()
	_banner.theme_type_variation = &"HeaderLabel"
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.visible = false
	add_child(_banner)


## Static facts of the run that is about to start.
## paid: bits of the challenges of this dish that are done for good.
func set_run_info(dish: int, run_number: int, goal: float, can_switch: bool, paid: int = 0) -> void:
	_dish_label.text = DishDefs.name_key(dish)
	_dish_label.add_theme_color_override("font_color", Palette.mycelium(dish))
	_coverage.color = Palette.mycelium(dish)
	_goal.color = Palette.mycelium(dish)
	_feats.set_dish(dish, paid)
	_has_feats = run_number > 2 or dish > 0
	_feat_box.visible = _has_feats
	_run_label.text = tr("HUD_RUN").format({"run": run_number})
	_dish_row.visible = can_switch
	_banner.visible = false
	_first_run = run_number <= 1
	_run_number = run_number
	_fit_panels()
	set_goal(goal)


func set_goal(goal: float) -> void:
	_coverage.next_mark = goal
	_coverage.queue_redraw()
	var punch: bool = not _goal_text.is_empty()
	_goal_text = tr("HUD_GOAL").format({"goal": roundi(goal * 100.0)})
	_goal_to = goal
	_goal_from = 0.0
	for step: float in DishGoals.STEPS:
		if step < goal - 0.001:
			_goal_from = step
	if punch:
		Juice.punch(_goal, 0.12, 0.3)


## taught: how many of pull, burst and cut the player knows. Meters appear with them.
func set_lessons(taught: int, with_keys: bool) -> void:
	if _energy.visible != (taught >= 1) or _burst.visible != (taught >= 2):
		_energy.visible = taught >= 1
		_burst.visible = taught >= 2
		_fit_panels()
	_taught = taught
	_legend.show_rows(taught, with_keys)
	_legend_chip.visible = _wants_legend()


## Buttons that only make sense before the spore is dropped.
func set_ready_mode(ready: bool) -> void:
	_mutations.visible = ready and not _first_run
	if not ready and _news.visible:
		set_news("")
	if not ready and _dish_row.visible:
		_dish_row.visible = false
		_fit_panels()


## What is new on this dish. It takes the place of the challenges until the spore is dropped,
## so the panel never grows into the buttons of a phone.
func set_news(key: String) -> void:
	_news.text = key
	_news.visible = not key.is_empty()
	_feat_box.visible = _has_feats and key.is_empty()
	_fit_panels()


## Greys out the way to a dish that does not exist or is not open yet.
func set_dish_steps(back: bool, forward: bool) -> void:
	for index: int in _dish_row.get_child_count():
		var button: Button = _dish_row.get_child(index)
		button.disabled = not (back if index == 0 else forward)


## The legend goes once the hand knows its three gestures. The pause menu keeps it.
func _wants_legend() -> bool:
	return _taught > 0 and _run_number <= (LEGEND_RUNS_PHONE if Mobile.is_phone() else LEGEND_RUNS)


## The readouts step back while the dish has its great moment.
func step_back(back: bool) -> void:
	var alpha: float = 0.18 if back else 1.0
	for panel: PanelContainer in _panels:
		create_tween().tween_property(panel, "modulate:a", alpha, 0.35)
	_legend_chip.visible = not back and _wants_legend()
	_pause.visible = not back


func refresh(sim: DishSim, bank: int) -> void:
	var earned: int = sim.earned()
	# Twenty new numbers a second are as many as anybody reads, each one lays the panel out.
	var now: int = Time.get_ticks_msec()
	var due: bool = now - _counted_at >= 50 or sim.phase != DishSim.Phase.RUNNING
	if earned != _shown_biomass and due:
		_counted_at = now
		_shown_biomass = earned
		_biomass.text = str(earned)
		if bank != _shown_bank:
			_shown_bank = bank
			_bank.text = tr("HUD_BANK").format({"bank": bank})
		if _bank.visible != (bank > 0):
			_bank.visible = bank > 0
			_fit_panels()
	var seconds: int = ceili(sim.seconds_left())
	if seconds != _shown_seconds:
		_shown_seconds = seconds
		_time.text = str(seconds)
		var urgent: bool = seconds <= 5 and sim.phase == DishSim.Phase.RUNNING
		_time.color = Palette.negative() if urgent else Palette.TEXT_DIM
		if urgent:
			Audio.play_sfx(&"tick")
	_time.value = float(sim.ticks_left) / float(maxi(sim.params.run_ticks, 1))
	var share: float = 1.0 if sim.consumed else sim.grid.coverage()
	var percent: int = floori(share * 100.0)
	if percent != _shown_percent:
		_shown_percent = percent
		_coverage.text = "%d%%" % percent
	_coverage.value = share
	_goal.share = (share - _goal_from) / maxf(_goal_to - _goal_from, 0.01)
	_goal.alarm = sim.threats.strains_alive > 0 and not sim.consumed
	var goal_text: String = _goal_text
	_goal.stand = sim.stand.is_active() and not sim.consumed
	if sim.consumed:
		goal_text = tr("HUD_GOAL_DONE")
	elif _goal.alarm:
		goal_text = tr("HUD_STRAIN")
	elif _goal.stand:
		_goal.share = sim.stand.progress()
		var hold: String = "HUD_HOLD" if sim.stand.is_holding else "HUD_HOLD_LOST"
		goal_text = tr(hold).format({"seconds": ceili(sim.stand.seconds_left())})
		_goal.lost = not sim.stand.is_holding
		_goal.fury = sim.stand.assault.fury_level()
	if _stand_card.visible != _goal.stand:
		_stand_card.visible = _goal.stand
		_stand_name.text = "STAND_%d" % sim.spec.dish
		_fit_panels()
	# Set once: every other text is a new drawing.
	_goal.text = goal_text
	if _feats.refresh(sim):
		Audio.play_sfx_pitched(&"buy", 1.5)
	_energy_bar.value = sim.energy / maxf(sim.params.energy_max, 1.0)
	_burst_bar.value = 1.0 - sim.burst_cooldown_left()
	if sim.chain != _shown_chain:
		_shown_chain = sim.chain
		if sim.chain >= 2:
			_chain.text = tr("HUD_CHAIN").format({"chain": sim.chain})
		else:
			_chain.text = ""


## One contextual line at the bottom. Empty key hides it. It is always solid: it slides in from
## under the edge and out again, and it stays long enough to be read (unless at_once).
func set_hint(key: String, at_once: bool = false) -> void:
	if key == _hint_key:
		return
	var now: int = Time.get_ticks_msec()
	if key.is_empty() and not at_once and now - _hinted_at < HINT_LEAST_MSEC:
		return
	var was_up: bool = not _hint_key.is_empty()
	_hint_key = key
	if key.is_empty():
		_slide_hint(false)
		return
	_hinted_at = now
	_hint.text = key
	if not was_up:
		_slide_hint(true)


func _slide_hint(up: bool) -> void:
	if _hint_slide != null:
		_hint_slide.kill()
	if up:
		_hint_dock.visible = true
	if Juice.reduced_motion:
		_place_hint(0.0 if up else HINT_DEPTH)
		_hint_dock.visible = up
		return
	_hint_slide = create_tween()
	_hint_slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if up else Tween.EASE_IN)
	var from: float = _hint_dock.offset_bottom + HINT_GAP
	_hint_slide.tween_method(_place_hint, from, 0.0 if up else HINT_DEPTH, 0.22)
	if not up:
		_hint_slide.tween_callback(_hint_dock.hide)


func _place_hint(down: float) -> void:
	_hint_dock.offset_top = down - 90.0
	_hint_dock.offset_bottom = down - HINT_GAP


func hint_key() -> String:
	return _hint_key


## Big word across the dish for the moment a run ends.
func show_banner(key: String, color: Color) -> void:
	_banner.text = key
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_color_override("font_outline_color", Color(0.0, 0.04, 0.03, 0.9))
	_banner.add_theme_constant_override("outline_size", 24)
	_banner.modulate.a = 1.0
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	Juice.pop(_banner, 0.4, 0.6)


func hide_banner() -> void:
	_banner.visible = false


func _build_left() -> void:
	var panel: PanelContainer = _panel()
	var column: VBoxContainer = _column(panel)
	_dish_label = _label(column, &"SectionLabel")
	_run_label = _label(column, &"DimLabel", false)
	_dish_row = HBoxContainer.new()
	_dish_row.visible = false
	column.add_child(_dish_row)
	_step_button(_dish_row, "HUD_DISH_PREV", -1)
	_step_button(_dish_row, "HUD_DISH_NEXT", 1)
	Events.input_device_changed.connect(func(_device: int) -> void: _show_glyphs())
	_gap(column, 10.0)
	var caption: HBoxContainer = HBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(caption)
	var biomass: Label = _label(caption, &"SectionLabel")
	biomass.text = "HUD_BIOMASS"
	biomass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chain = _label(caption, &"SectionLabel", false)
	_chain.add_theme_color_override("font_color", Palette.nutrient())
	var screen: PanelContainer = PanelContainer.new()
	screen.theme_type_variation = &"ReadoutPanel"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(screen)
	_biomass = _label(screen, &"ScoreLabel", false)
	_biomass.add_theme_color_override("font_color", Palette.nutrient())
	_biomass.text = "0"
	_bank = _label(column, &"DimLabel", false)
	_feat_box = _meter(column, "HUD_FEATS")
	_feats = FeatList.new()
	_feat_box.add_child(_feats)
	_news = _label(column, &"HintLabel")
	_news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_news.visible = false
	_pin(panel, Control.PRESET_TOP_LEFT)


func _build_right() -> void:
	var panel: PanelContainer = _panel()
	var column: VBoxContainer = _column(panel)
	var dials: HBoxContainer = HBoxContainer.new()
	dials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dials.add_theme_constant_override("separation", 16)
	column.add_child(dials)
	_time = _dial(dials, "HUD_TIME", Palette.TEXT_DIM)
	_coverage = _dial(dials, "HUD_COVERED", Palette.ACCENT)
	_coverage.marks = DishGoals.STEPS
	_gap(column, 6.0)
	_goal = GoalPlate.new()
	column.add_child(_goal)
	_stand_card = VBoxContainer.new()
	_stand_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stand_card.add_theme_constant_override("separation", 0)
	_stand_card.visible = false
	column.add_child(_stand_card)
	var title: Label = _label(_stand_card, &"HintLabel")
	title.text = "HUD_STAND"
	title.add_theme_color_override("font_color", Palette.nutrient())
	_stand_name = _label(_stand_card, &"DimLabel")
	_stand_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_energy = _meter(column, "HUD_ENERGY")
	_energy_bar = _vial(_energy, Palette.ACCENT)
	_burst = _meter(column, "HUD_BURST")
	_burst_bar = _vial(_burst, Palette.SPORE)
	_pin(panel, Control.PRESET_TOP_RIGHT)


func _dial(parent: Control, caption: String, color: Color) -> Dial:
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	var dial: Dial = Dial.new()
	dial.color = color
	dial.custom_minimum_size = Vector2(158.0, 158.0)
	column.add_child(dial)
	var label: Label = _label(column, &"SectionLabel")
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return dial


func _build_bottom() -> void:
	_hint_chip = PanelContainer.new()
	_hint_chip.theme_type_variation = &"ChipPanel"
	_hint_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_dock = CenterContainer.new()
	_hint_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_place_hint(HINT_DEPTH)
	_hint_dock.visible = false
	add_child(_hint_dock)
	_hint_dock.add_child(_hint_chip)
	_hint = Label.new()
	_hint.theme_type_variation = &"HintLabel"
	_hint_chip.add_child(_hint)
	_pause = _corner_button("GAME_PAUSE", Control.PRESET_BOTTOM_RIGHT, &"pause")
	_pause.name = "PauseButton"
	_pause.pressed.connect(pause_pressed.emit)
	_mutations = _corner_button("GAME_MUTATIONS", Control.PRESET_BOTTOM_LEFT, &"action_secondary")
	_mutations.name = "MutationsButton"
	_mutations.pressed.connect(mutations_pressed.emit)
	_legend = ControlsLegend.new()
	_legend_chip = PanelContainer.new()
	_legend_chip.theme_type_variation = &"ChipPanel"
	_legend_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_chip.add_child(_legend)
	add_child(_legend_chip)
	_pin(_legend_chip, Control.PRESET_BOTTOM_LEFT)
	_legend_chip.offset_top -= 96.0
	_legend_chip.offset_bottom -= 96.0


## Pins a control to a corner with the edge margin and lets it grow away from that corner.
func _pin(control: Control, preset: Control.LayoutPreset) -> void:
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, int(EDGE))
	var right: bool = preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT
	var bottom: bool = preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_BOTTOM_RIGHT
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	if Mobile.is_phone():
		_enlarge(control, Vector2(1.0 if right else 0.0, 1.0 if bottom else 0.0))


## A phone is small but wide: the readouts grow out of their corners toward the dish.
func _enlarge(control: Control, corner: Vector2) -> void:
	control.scale = Vector2.ONE * PHONE_SCALE
	control.pivot_offset = control.size * corner
	control.resized.connect(func() -> void: control.pivot_offset = control.size * corner)


func _panel() -> PanelContainer:
	var panel: PanelContainer = InstrumentPanel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	add_child(panel)
	_panels.append(panel)
	return panel


func _column(panel: PanelContainer) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	return column


func _label(parent: Control, variation: StringName, translate: bool = true) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not translate:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	return label


func _gap(parent: Control, height: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)


func _vial(parent: Control, color: Color) -> Vial:
	var vial: Vial = Vial.new()
	vial.color = color
	parent.add_child(vial)
	return vial


## Panels grow by themselves but shrink only when asked to.
func _fit_panels() -> void:
	for panel: PanelContainer in _panels:
		panel.reset_size.call_deferred()


## A captioned group that can be hidden as one piece.
func _meter(parent: Control, caption: String) -> VBoxContainer:
	var group: VBoxContainer = VBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation", 4)
	parent.add_child(group)
	_gap(group, 4.0)
	_label(group, &"SectionLabel").text = caption
	return group


func _corner_button(text: String, preset: Control.LayoutPreset, action: StringName) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(220.0, 92.0 if Mobile.is_phone() else 64.0)
	add_child(button)
	_pin(button, preset)
	_glyph_buttons[button] = [text, action]
	_show_glyph(button)
	return button


## With a gamepad a button that cannot take the focus says which button presses it.
func _show_glyphs() -> void:
	for button: Button in _glyph_buttons:
		_show_glyph(button)


func _show_glyph(button: Button) -> void:
	var entry: Array = _glyph_buttons[button]
	var key: String = entry[0]
	var action: StringName = entry[1]
	var glyph: String = InputHints.glyph(action)
	if InputHints.device != InputGlyphs.Device.GAMEPAD or glyph.is_empty():
		button.text = key
		return
	button.text = "%s   %s" % [tr(key), glyph]


func _step_button(parent: Control, text: String, direction: int) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(dish_step_pressed.emit.bind(direction))
	if Mobile.is_phone():
		button.custom_minimum_size.y = 84.0
	parent.add_child(button)
	_glyph_buttons[button] = [text, &"page_prev" if direction < 0 else &"page_next"]
	_show_glyph(button)
