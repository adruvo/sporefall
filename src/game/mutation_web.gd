class_name MutationWeb
extends Control
## The mutation web: five arms around the spore. Focus or hover a node to read what it
## will do, press it (or Buy) to spend biomass. Closing it starts the next run.

signal closed

const DETAIL_WIDTH: float = 580.0
const ARM_NAMES: PackedStringArray = [
	"ARM_GROWTH", "ARM_FEEDING", "ARM_SPORES", "ARM_WAR", "ARM_CONTROL"
]

var _nodes: Dictionary[String, MutationNode] = {}
var _selected: MutationDef
var _content: Control
var _web: Control
var _bank: Label
var _arm: Label
var _title: Label
var _badge: PanelContainer
var _description: Label
var _level: Label
var _effect: Label
var _cost: Label
var _buy: Button
var _grow: Button
var _done: bool = false
## Pixels between two rings. Glides to its goal when the web opens up.
var _unit: float = 0.0


func _ready() -> void:
	name = "MutationWeb"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = Control.new()
	SafeArea.keep(_content)
	add_child(_content)
	_web = Control.new()
	_web.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_web.offset_right = -DETAIL_WIDTH - 60.0
	_web.offset_left = 20.0
	_web.offset_top = 20.0
	_web.offset_bottom = -20.0
	_web.draw.connect(_draw_links)
	_content.add_child(_web)
	for def: MutationDef in MutationDefs.all():
		var node: MutationNode = MutationNode.new()
		node.def = def
		node.name = "Node_" + def.id
		node.focus_entered.connect(_select.bind(def))
		node.pressed.connect(_on_node_pressed.bind(def))
		_web.add_child(node)
		_nodes[def.id] = node
	_build_header()
	_build_detail()
	_web.resized.connect(func() -> void: _zoom_to(_wanted_unit()))
	_refresh()
	focus_best()
	Juice.fade_in(self, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()


func node_for(id: String) -> MutationNode:
	return _nodes.get(id)


func grow_button() -> Button:
	return _grow


func close() -> void:
	if _done:
		return
	_done = true
	Save.save_game()
	UiOverlay.close(self)
	closed.emit()


## Buys the next level of a node if the save allows it. Returns true when it did.
func buy(def: MutationDef) -> bool:
	var node: MutationNode = _nodes[def.id]
	if not SaveProfile.buy_mutation(Save.data, def):
		Audio.play_ui(&"ui_error")
		return false
	Save.save_game()
	Audio.play_sfx(&"buy")
	node.celebrate()
	_refresh()
	return true


## Opens on the cheapest mutation that can be bought, or on the way out when none can.
func focus_best() -> void:
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	var def: MutationDef = MutationRules.cheapest(levels, _top_dish())
	if def == null:
		UiOverlay.focus(_grow)
		return
	_select(def)
	var affordable: bool = _nodes[def.id].state == MutationNode.State.AFFORDABLE
	UiOverlay.focus(_nodes[def.id] if affordable else _grow)


## The demo never opens the second dish, so its nodes stay sealed there.
func _top_dish() -> int:
	if not Platform.entitlements.is_full_game():
		return 0
	return SaveProfile.top_dish(Save.data)


func _center() -> Vector2:
	return _web.size * 0.5 + Vector2(0.0, 16.0)


func _wanted_unit() -> float:
	var rings: float = 2.0
	for def: MutationDef in MutationDefs.all():
		if _nodes[def.id].visible:
			rings = maxf(rings, def.ring)
	return minf(_web.size.x, _web.size.y - 40.0) / (2.0 * rings + 1.0)


func _spot(def: MutationDef) -> Vector2:
	var angle: float = -PI * 0.5 + TAU * float(def.arm) / 5.0 + def.offset
	return _center() + Vector2.RIGHT.rotated(angle) * def.ring * _unit


## Fits the known part of the web into the screen, the first nodes are big.
func _fit_web() -> void:
	var wanted: float = _wanted_unit()
	if _unit <= 0.0 or Juice.reduced_motion:
		_zoom_to(wanted)
		return
	var tween: Tween = create_tween()
	tween.tween_method(_zoom_to, _unit, wanted, 0.35).set_trans(Tween.TRANS_SINE)


func _zoom_to(unit: float) -> void:
	_unit = unit
	_place_nodes()


func _place_nodes() -> void:
	var scale_factor: float = clampf(_unit / 118.0, 0.6, 1.4)
	for def: MutationDef in MutationDefs.all():
		var node: MutationNode = _nodes[def.id]
		node.scale = Vector2.ONE * scale_factor
		node.position = _spot(def) - node.size * 0.5
	_web.queue_redraw()


func _draw_links() -> void:
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	var center: Vector2 = _center()
	for def: MutationDef in MutationDefs.all():
		if not _nodes[def.id].visible:
			continue
		var color: Color = Palette.arm(def.arm)
		var owned: bool = MutationRules.level_of(levels, def.id) > 0
		if def.links.is_empty():
			_link(center, _spot(def), color, owned)
		for link: String in def.links:
			if not _nodes[link].visible:
				continue
			var other: MutationDef = MutationDefs.by_id(link)
			var both: bool = owned and MutationRules.level_of(levels, link) > 0
			_link(_spot(other), _spot(def), color, both)
	var unit: float = minf(_unit, 140.0)
	_web.draw_circle(center, unit * 0.62, Color(Palette.MYCELIUM, 0.12), true, -1.0, true)
	_web.draw_circle(center, unit * 0.4, Palette.MYCELIUM.darkened(0.5), true, -1.0, true)
	_web.draw_arc(center, unit * 0.4, 0.0, TAU, 40, Palette.MYCELIUM_HOT, 4.0, true)
	_web.draw_circle(center, unit * 0.14, Palette.MYCELIUM_HOT, true, -1.0, true)


func _link(from: Vector2, to: Vector2, color: Color, alive: bool) -> void:
	if alive:
		_web.draw_line(from, to, Color(color, 0.25), 12.0, true)
		_web.draw_line(from, to, color, 4.0, true)
	else:
		_web.draw_line(from, to, Color(Palette.OUTLINE, 0.9), 3.0, true)


func _build_header() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.position = Vector2(48.0, 36.0)
	_content.add_child(column)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "WEB_TITLE"
	column.add_child(title)
	_bank = Label.new()
	_bank.theme_type_variation = &"AccentLabel"
	_bank.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bank.add_theme_color_override("font_color", Palette.nutrient())
	column.add_child(_bank)


func _build_detail() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(DETAIL_WIDTH, 0.0)
	_content.add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -DETAIL_WIDTH - 40.0
	panel.offset_right = -40.0
	panel.offset_top = 40.0
	panel.offset_bottom = -40.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_arm = _label(column, &"SectionLabel")
	_arm.uppercase = true
	_title = _label(column, &"AccentLabel")
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Palette.TEXT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge = PanelContainer.new()
	_badge.theme_type_variation = &"BadgePanel"
	_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_badge)
	_label(_badge, &"SectionLabel").text = tr("WEB_RULE_BADGE")
	_description = _label(column, &"Label")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size = Vector2(DETAIL_WIDTH - 100.0, 150.0)
	_level = _label(column, &"DimLabel")
	_effect = _label(column, &"ValueLabel")
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_cost = _label(column, &"AccentLabel")
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.text = "WEB_BUY"
	_buy.custom_minimum_size = Vector2(0.0, 76.0)
	_buy.pressed.connect(_on_buy_pressed)
	column.add_child(_buy)
	_grow = Button.new()
	_grow.name = "Grow"
	_grow.text = "WEB_GROW"
	_grow.custom_minimum_size = Vector2(0.0, 84.0)
	_grow.pressed.connect(close)
	column.add_child(_grow)
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_BUY", "HINT_GROW"])
	column.add_child(hints)


func _label(parent: Control, variation: StringName) -> Label:
	var label: Label = Label.new()
	if variation != &"Label":
		label.theme_type_variation = variation
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	return label


func _state_of(def: MutationDef, levels: Dictionary[String, int], bank: int) -> MutationNode.State:
	var owned: int = MutationRules.level_of(levels, def.id)
	if owned >= def.max_level:
		return MutationNode.State.MAXED
	if _top_dish() < def.dish_required:
		return MutationNode.State.LOCKED
	if not MutationRules.is_reachable(def, levels):
		return MutationNode.State.HIDDEN
	if bank >= MutationRules.cost_of(def, owned):
		return MutationNode.State.AFFORDABLE
	return MutationNode.State.TOO_EXPENSIVE


func _refresh() -> void:
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	var bank: int = SaveProfile.biomass(Save.data)
	_bank.text = tr("WEB_BANK").format({"bank": bank})
	for def: MutationDef in MutationDefs.all():
		var node: MutationNode = _nodes[def.id]
		var owned: int = MutationRules.level_of(levels, def.id)
		node.cost = MutationRules.cost_of(def, owned)
		node.set_state(owned, _state_of(def, levels, bank))
	for def: MutationDef in MutationDefs.all():
		_nodes[def.id].visible = _is_shown(def)
	_fit_web()
	if _selected == null:
		_selected = MutationDefs.all()[0]
	_show_detail()


## Known nodes, and as bare dots the ones right behind them. The rest of the web stays out
## of sight until it matters.
func _is_shown(def: MutationDef) -> bool:
	if _nodes[def.id].is_known():
		return true
	if _nodes[def.id].state == MutationNode.State.LOCKED:
		return false
	for link: String in def.links:
		if _nodes[link].is_known():
			return true
	return false


func _select(def: MutationDef) -> void:
	_selected = def
	_show_detail()


func _show_detail() -> void:
	var def: MutationDef = _selected
	var node: MutationNode = _nodes[def.id]
	var color: Color = Palette.arm(def.arm)
	_arm.text = tr(ARM_NAMES[def.arm])
	_arm.add_theme_color_override("font_color", color)
	var can_buy: bool = node.state == MutationNode.State.AFFORDABLE
	_buy.disabled = not can_buy
	_buy.theme_type_variation = &"PrimaryButton" if can_buy else &""
	_grow.theme_type_variation = &"" if can_buy else &"PrimaryButton"
	_badge.visible = false
	_effect.text = ""
	_cost.text = ""
	_title.text = tr(def.name_key())
	_description.text = tr(def.description_key())
	_badge.visible = def.is_rule()
	_level.text = tr("WEB_LEVEL").format({"level": node.level, "max": def.max_level})
	if not def.is_rule():
		var now: String = MutationRules.effect_text(def, node.level)
		var next: String = MutationRules.effect_text(def, mini(node.level + 1, def.max_level))
		if node.state == MutationNode.State.MAXED:
			_effect.text = tr("WEB_EFFECT_MAX").format({"now": now})
		else:
			_effect.text = tr("WEB_EFFECT").format({"now": now, "next": next})
	if node.state == MutationNode.State.MAXED:
		_cost.text = tr("WEB_MAXED")
		_cost.add_theme_color_override("font_color", color)
		return
	var cost: int = MutationRules.cost_of(def, node.level)
	_cost.text = tr("WEB_COST").format({"cost": cost})
	_cost.add_theme_color_override(
		"font_color", Palette.nutrient() if can_buy else Palette.negative()
	)


func _on_node_pressed(def: MutationDef) -> void:
	_select(def)
	buy(def)


func _on_buy_pressed() -> void:
	if _selected != null:
		buy(_selected)
