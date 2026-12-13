class_name GameHud
extends Control
## Heads-up display of a run: biomass, chain, clock, coverage, energy, burst, hints.
## Shows what it is told; knows no rules.

signal pause_pressed
signal mutations_pressed
signal dish_step_pressed(direction: int)

const PANEL_WIDTH: float = 400.0
const EDGE: float = 40.0

var _dish_label: Label
var _run_label: Label
var _biomass: Label
var _bank: Label
var _chain: Label
var _time: Label
var _time_bar: ProgressBar
var _coverage: Label
var _coverage_note: Label
var _energy_bar: ProgressBar
var _burst_bar: ProgressBar
var _hint_chip: PanelContainer
var _hint: Label
var _banner: Label
var _mutations: Button
var _dish_row: HBoxContainer
var _shown_biomass: int = -1
var _shown_seconds: int = -1
var _shown_percent: int = -1
var _shown_chain: int = 0
var _hint_key: String = ""
var _goal: float = 0.9
var _best: float = 0.0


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
func set_run_info(dish: int, run_number: int, goal: float, best: float, can_switch: bool) -> void:
	_dish_label.text = DishDefs.name_key(dish)
	_run_label.text = tr("HUD_RUN").format({"run": run_number})
	_goal = goal
	_best = best
	_dish_row.visible = can_switch
	_shown_percent = -1
	_banner.visible = false


## Buttons that only make sense before the spore is dropped.
func set_ready_mode(ready: bool) -> void:
	_mutations.visible = ready
	if not ready:
		_dish_row.visible = false


func refresh(sim: DishSim, bank: int) -> void:
	var earned: int = sim.earned()
	if earned != _shown_biomass:
		var grew: bool = earned > _shown_biomass and _shown_biomass >= 0
		_shown_biomass = earned
		_biomass.text = str(earned)
		_bank.text = tr("HUD_BANK").format({"bank": bank})
		if grew:
			_biomass.pivot_offset = _biomass.size * Vector2(0.0, 0.5)
			Juice.punch(_biomass, 0.1, 0.14)
	var seconds: int = ceili(sim.seconds_left())
	if seconds != _shown_seconds:
		_shown_seconds = seconds
		_time.text = str(seconds)
		var urgent: bool = seconds <= 5 and sim.phase == DishSim.Phase.RUNNING
		_time.add_theme_color_override("font_color", Palette.negative() if urgent else Palette.TEXT)
		if urgent:
			_time.pivot_offset = _time.size * Vector2(0.0, 0.5)
			Juice.punch(_time, 0.18, 0.2)
			Audio.play_sfx(&"tick")
	_time_bar.value = float(sim.ticks_left) / float(maxi(sim.params.run_ticks, 1))
	var share: float = 1.0 if sim.consumed else sim.grid.coverage()
	var percent: int = floori(share * 100.0)
	if percent != _shown_percent:
		_shown_percent = percent
		_coverage.text = "%d%%" % percent
		_coverage_note.text = tr("HUD_GOAL").format(
			{"goal": roundi(_goal * 100.0), "best": floori(_best * 100.0)}
		)
	_energy_bar.value = sim.energy / maxf(sim.params.energy_max, 1.0)
	_burst_bar.value = 1.0 - sim.burst_cooldown_left()
	if sim.chain != _shown_chain:
		_shown_chain = sim.chain
		_chain.visible = sim.chain >= 2
		if sim.chain >= 2:
			_chain.text = tr("HUD_CHAIN").format({"chain": sim.chain})
			_chain.pivot_offset = _chain.size * Vector2(0.0, 0.5)
			Juice.punch(_chain, 0.2, 0.18)


## One contextual line at the bottom. Empty key hides it.
func set_hint(key: String) -> void:
	if key == _hint_key:
		return
	_hint_key = key
	_hint.text = key
	if key.is_empty():
		Juice.fade_out(_hint_chip, 0.2)
		return
	Juice.fade_in(_hint_chip, 0.25)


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


## Lets the word go softly, so nothing covers the last look at the dish.
func fade_banner() -> void:
	if _banner.visible and _banner.modulate.a >= 1.0:
		Juice.fade_out(_banner, 0.5)


func hide_banner() -> void:
	_banner.visible = false


func _build_left() -> void:
	var panel: PanelContainer = _panel()
	var column: VBoxContainer = _column(panel)
	_dish_label = _label(column, &"SectionLabel")
	_dish_label.uppercase = true
	_run_label = _label(column, &"DimLabel", false)
	_dish_row = HBoxContainer.new()
	_dish_row.visible = false
	column.add_child(_dish_row)
	_step_button(_dish_row, "HUD_DISH_PREV", -1)
	_step_button(_dish_row, "HUD_DISH_NEXT", 1)
	_gap(column, 10.0)
	_label(column, &"SectionLabel").text = "HUD_BIOMASS"
	_biomass = _label(column, &"ScoreLabel", false)
	_biomass.add_theme_color_override("font_color", Palette.nutrient())
	_biomass.text = "0"
	_bank = _label(column, &"DimLabel", false)
	_chain = _label(column, &"AccentLabel", false)
	_chain.add_theme_color_override("font_color", Palette.nutrient())
	_chain.visible = false
	_pin(panel, Control.PRESET_TOP_LEFT)


func _build_right() -> void:
	var panel: PanelContainer = _panel()
	var column: VBoxContainer = _column(panel)
	_label(column, &"SectionLabel").text = "HUD_TIME"
	_time = _label(column, &"ScoreLabel", false)
	_time_bar = _bar(column, Palette.TEXT_DIM)
	_gap(column, 10.0)
	_label(column, &"SectionLabel").text = "HUD_COVERED"
	_coverage = _label(column, &"ScoreLabel", false)
	_coverage.add_theme_color_override("font_color", Palette.ACCENT)
	_coverage_note = _label(column, &"DimLabel", false)
	_gap(column, 10.0)
	_label(column, &"SectionLabel").text = "HUD_ENERGY"
	_energy_bar = _bar(column, Palette.ACCENT)
	_gap(column, 4.0)
	_label(column, &"SectionLabel").text = "HUD_BURST"
	_burst_bar = _bar(column, Palette.SPORE)
	_pin(panel, Control.PRESET_TOP_RIGHT)


func _build_bottom() -> void:
	_hint_chip = PanelContainer.new()
	_hint_chip.theme_type_variation = &"ChipPanel"
	_hint_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_chip.modulate.a = 0.0
	var holder: CenterContainer = CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -150.0
	holder.offset_bottom = -44.0
	add_child(holder)
	holder.add_child(_hint_chip)
	_hint = Label.new()
	_hint.theme_type_variation = &"HintLabel"
	_hint_chip.add_child(_hint)
	var pause: Button = _corner_button("GAME_PAUSE", Control.PRESET_BOTTOM_RIGHT)
	pause.name = "PauseButton"
	pause.pressed.connect(pause_pressed.emit)
	_mutations = _corner_button("GAME_MUTATIONS", Control.PRESET_BOTTOM_LEFT)
	_mutations.name = "MutationsButton"
	_mutations.pressed.connect(mutations_pressed.emit)
	var legend: VBoxContainer = VBoxContainer.new()
	legend.name = "Controls"
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_constant_override("separation", 8)
	add_child(legend)
	var actions: Array[StringName] = [&"action_primary", &"action_secondary", &"pause"]
	var labels: Array[String] = ["HINT_PULL", "HINT_CUT", "HINT_PAUSE"]
	for index: int in actions.size():
		var bar: HintBar = HintBar.new()
		bar.set_hints([actions[index]] as Array[StringName], [labels[index]] as Array[String])
		legend.add_child(bar)
	_pin(legend, Control.PRESET_BOTTOM_LEFT)
	legend.offset_top -= 96.0
	legend.offset_bottom -= 96.0


## Pins a control to a corner with the edge margin and lets it grow away from that corner.
func _pin(control: Control, preset: Control.LayoutPreset) -> void:
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, int(EDGE))
	var right: bool = preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT
	var bottom: bool = preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_BOTTOM_RIGHT
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END


func _panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"HudPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	add_child(panel)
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


func _bar(parent: Control, color: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 14.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar


func _corner_button(text: String, preset: Control.LayoutPreset) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(220.0, 64.0)
	add_child(button)
	_pin(button, preset)
	return button


func _step_button(parent: Control, text: String, direction: int) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(dish_step_pressed.emit.bind(direction))
	parent.add_child(button)
