class_name MutationWeb
extends Control
## The mutation web under the microscope: one page of nodes for every dish the colony knows.
## Focus or hover a node to read what it will do, press it (or Buy) to spend biomass. The
## sides of a fork can be turned for free. Closing it starts the next run.

signal closed

## The tabs of the pages stand on the left of the lens.
const TAB_ROOM: float = 110.0
const ARM_NAMES: PackedStringArray = [
	"ARM_GROWTH", "ARM_FEEDING", "ARM_SPORES", "ARM_WAR", "ARM_CONTROL"
]

var _detail_width: float = 700.0 if Mobile.is_phone() else 580.0
var _nodes: Dictionary[String, MutationNode] = {}
var _selected: MutationDef
var _content: Control
var _web: WebStage
var _page: int = 0
var _tabs: Array[PageTab] = []
var _page_name: Label
var _adapted: VBoxContainer
var _adapted_text: Label
var _adapted_bar: Vial
var _bank: Label
var _arm: Label
var _title: Label
var _badge: PanelContainer
var _badge_text: Label
var _description: Label
var _made_for: Label
var _picture: MutationMovie
var _hints: HintBar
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
	Parts.dim(self, 0.88)
	_content = Control.new()
	SafeArea.keep(_content)
	add_child(_content)
	_web = WebStage.new()
	_web.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_web.offset_right = -_detail_width - 60.0
	_web.offset_left = 20.0
	_web.offset_top = 20.0
	_web.offset_bottom = -20.0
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
	_build_tabs()
	_build_detail()
	_page = mini(SaveProfile.current_dish(Save.data), _top_dish())
	_web.resized.connect(func() -> void: _zoom_to(_wanted_unit()))
	_refresh()
	focus_best()
	Juice.fade_in(self, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()
	elif event.is_action_pressed(&"page_prev"):
		get_viewport().set_input_as_handled()
		step_page(-1)
	elif event.is_action_pressed(&"page_next"):
		get_viewport().set_input_as_handled()
		step_page(1)


## Page of the web that is under the lens.
func page() -> int:
	return _page


func step_page(direction: int) -> void:
	show_page(posmod(_page + direction, DishDefs.DISH_COUNT))


func show_page(new_page: int) -> void:
	if new_page == _page:
		return
	_page = new_page
	_unit = 0.0 if Juice.reduced_motion else _wanted_unit() * 0.55
	Audio.play_ui(&"ui_move")
	_refresh()
	_focus_page()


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


## Buys the next level of a node, or turns a fork to it. Returns true when it did.
func buy(def: MutationDef) -> bool:
	var node: MutationNode = _nodes[def.id]
	if SaveProfile.turn_fork(Save.data, def):
		Save.save_game()
		Audio.play_sfx(&"turn")
		node.celebrate()
		_refresh()
		return true
	if not SaveProfile.buy_mutation(Save.data, def):
		Audio.play_ui(&"ui_error")
		return false
	Save.save_game()
	Audio.play_sfx(&"buy")
	node.celebrate()
	_refresh()
	return true


## Opens on the cheapest mutation that can be bought, on the page of the dish if there is
## one, or on the way out when none can.
func focus_best() -> void:
	var here: MutationDef = _cheapest_affordable(_page)
	if here == null:
		here = _cheapest_affordable(-1)
	if here == null:
		var next: MutationDef = MutationRules.cheapest(
			SaveProfile.mutation_levels(Save.data), _top_dish()
		)
		if next != null:
			_open_page(next.dish_required)
			_select(next)
		UiOverlay.focus(_grow)
		return
	_open_page(here.dish_required)
	_select(here)
	UiOverlay.focus(_nodes[here.id])


func _first_of_page() -> MutationDef:
	for def: MutationDef in MutationDefs.all():
		if def.dish_required == _page:
			return def
	return MutationDefs.all()[0]


func _open_page(new_page: int) -> void:
	if new_page != _page:
		_page = new_page
		_unit = 0.0
		_refresh()


func _focus_page() -> void:
	if _is_sealed():
		UiOverlay.focus(_grow)
		return
	var def: MutationDef = _cheapest_affordable(_page)
	if def == null:
		for other: MutationDef in MutationDefs.all():
			if other.dish_required == _page and _nodes[other.id].is_known():
				def = other
				break
	if def != null:
		_select(def)
		UiOverlay.focus(_nodes[def.id])


## Page -1 asks all of them. Null when the biomass reaches for nothing.
func _cheapest_affordable(on_page: int) -> MutationDef:
	var best: MutationDef = null
	for def: MutationDef in MutationDefs.all():
		var node: MutationNode = _nodes[def.id]
		if node.state != MutationNode.State.AFFORDABLE:
			continue
		if on_page >= 0 and def.dish_required != on_page:
			continue
		if best == null or node.cost < _nodes[best.id].cost:
			best = def
	return best


## The demo never opens the second dish, so its nodes stay sealed there.
func _top_dish() -> int:
	if not Platform.entitlements.is_full_game():
		return 0
	return SaveProfile.top_dish(Save.data)


func _center() -> Vector2:
	return _web.size * 0.5 + Vector2(TAB_ROOM * 0.5, 0.0)


func _lens_radius() -> float:
	return minf(_web.size.x - TAB_ROOM, _web.size.y) * 0.5 - 24.0


func _wanted_unit() -> float:
	var rings: float = 2.0
	for def: MutationDef in MutationDefs.all():
		if _nodes[def.id].visible or (_is_sealed() and def.dish_required == _page):
			rings = maxf(rings, def.ring)
	return _lens_radius() / (rings + 0.72)


func _spot(def: MutationDef) -> Vector2:
	return _center() + def.place() * _unit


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
	var scale_factor: float = clampf(_unit / 118.0, 0.6, 1.5)
	for def: MutationDef in MutationDefs.all():
		var node: MutationNode = _nodes[def.id]
		node.scale = Vector2.ONE * scale_factor
		node.position = _spot(def) - node.size * 0.5
	_update_links()


func _update_links() -> void:
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	_web.center = _center()
	_web.radius = _lens_radius()
	_web.unit = _unit
	_web.page = _page
	_set_hints(_is_sealed())
	_web.sealed = PackedVector2Array()
	if _is_sealed():
		for def: MutationDef in MutationDefs.all():
			if def.dish_required == _page:
				_web.sealed.append(_spot(def))
	_web.links.clear()
	_web.forks = PackedVector2Array()
	for def: MutationDef in MutationDefs.all():
		if not _nodes[def.id].visible:
			continue
		var owned: bool = MutationRules.level_of(levels, def.id) > 0
		if def.links.is_empty():
			_add_link(_center(), def, owned)
		for link: String in def.links:
			if _nodes[link].visible:
				var other: MutationDef = MutationDefs.by_id(link)
				_add_link(_spot(other), def, owned and MutationRules.level_of(levels, link) > 0)
		if def.is_fork() and def.offset < 0.0 and _nodes[def.id].is_known():
			_web.forks.append(_spot(def))
			_web.forks.append(_spot(MutationDefs.by_id(def.other_side)))
	_web.queue_redraw()


func _add_link(from: Vector2, def: MutationDef, alive: bool) -> void:
	var link: WebStage.WebLink = WebStage.WebLink.new()
	link.from = from
	link.to = _spot(def)
	link.color = Palette.arm(def.arm)
	link.alive = alive
	_web.links.append(link)


func _build_tabs() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.position = Vector2(36.0, 196.0)
	_content.add_child(column)
	for index: int in DishDefs.DISH_COUNT:
		var tab: PageTab = PageTab.new()
		tab.name = "Page_%d" % index
		tab.page = index
		tab.pressed.connect(show_page.bind(index))
		column.add_child(tab)
		_tabs.append(tab)
	_adapted = VBoxContainer.new()
	_adapted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_adapted.custom_minimum_size = Vector2(300.0, 0.0)
	_adapted.anchor_top = 1.0
	_adapted.anchor_bottom = 1.0
	_adapted.offset_left = 40.0
	_adapted.offset_bottom = -36.0
	_adapted.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_content.add_child(_adapted)
	_page_name = _label(_adapted, &"AccentLabel")
	_adapted_text = _label(_adapted, &"DimLabel")
	_adapted_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adapted_bar = Vial.new()
	_adapted_bar.custom_minimum_size = Vector2(0.0, 30.0)
	_adapted.add_child(_adapted_bar)


## Pages, their news and how used the colony is to the gel of this one.
func _show_pages() -> void:
	for tab: PageTab in _tabs:
		tab.show_state(
			tab.page == _page, _cheapest_affordable(tab.page) != null, tab.page > _top_dish()
		)
	var color: Color = Palette.mycelium(_page)
	_page_name.text = tr("WEB_PAGE_%d" % _page)
	_page_name.add_theme_color_override("font_color", color)
	var levels: Dictionary[String, int] = SaveProfile.mutation_levels(Save.data)
	var share: float = MutationRules.adaptation(
		levels, _page, SaveProfile.practice(Save.data, _page)
	)
	_adapted_text.visible = _page > 0 and not _is_sealed()
	_adapted_bar.visible = _page > 0 and not _is_sealed()
	_adapted_text.text = tr("WEB_ADAPTED").format({"share": roundi(share * 100.0)})
	_adapted_bar.value = share
	_adapted_bar.color = color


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
	var panel: PanelContainer = InstrumentPanel.new()
	panel.custom_minimum_size = Vector2(_detail_width, 0.0)
	_content.add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -_detail_width - 40.0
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
	_title.add_theme_font_size_override("font_size", 46 if Mobile.is_phone() else 40)
	_title.add_theme_color_override("font_color", Palette.TEXT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge = PanelContainer.new()
	_badge.theme_type_variation = &"BadgePanel"
	_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_badge)
	_badge_text = _label(_badge, &"SectionLabel")
	_picture = MutationMovie.new()
	_picture.custom_minimum_size = Vector2(0.0, 190.0 if Mobile.is_phone() else 250.0)
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_picture)
	_description = _label(column, &"Label")
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size = Vector2(_detail_width - 100.0, 116.0)
	_made_for = _label(column, &"Label")
	_made_for.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_level = _label(column, &"DimLabel")
	_effect = _label(column, &"ValueLabel")
	_cost = _label(column, &"AccentLabel")
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.text = "WEB_BUY"
	_buy.custom_minimum_size = Vector2(0.0, 76.0)
	PhonePage.touch(_buy)
	_buy.pressed.connect(_on_buy_pressed)
	column.add_child(_buy)
	_grow = Button.new()
	_grow.name = "Grow"
	_grow.text = "WEB_GROW"
	_grow.custom_minimum_size = Vector2(0.0, 84.0)
	PhonePage.touch(_grow)
	_grow.pressed.connect(close)
	column.add_child(_grow)
	_hints = HintBar.new()
	_set_hints(false)
	column.add_child(_hints)


## There is nothing to buy on a sealed page.
func _set_hints(is_sealed: bool) -> void:
	var accept: String = "HINT_GROW" if is_sealed else "HINT_BUY"
	var actions: Array[StringName] = [&"ui_accept", &"page_next", &"ui_cancel"]
	var labels: Array[String] = [accept, "HINT_PAGE", "HINT_GROW"]
	_hints.set_hints(
		actions.slice(0, 2 if is_sealed else 3), labels.slice(0, 2 if is_sealed else 3)
	)


func _label(parent: Control, variation: StringName) -> Label:
	var label: Label = Label.new()
	if variation != &"Label":
		label.theme_type_variation = variation
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	if Mobile.is_phone():
		var font_size: int = label.get_theme_font_size("font_size")
		label.add_theme_font_size_override("font_size", roundi(float(font_size) * 1.25))
	return label


func _state_of(def: MutationDef, levels: Dictionary[String, int], bank: int) -> MutationNode.State:
	var owned: int = MutationRules.level_of(levels, def.id)
	if owned >= def.max_level:
		return MutationNode.State.MAXED
	if _top_dish() < def.dish_required:
		return MutationNode.State.LOCKED
	if MutationRules.is_blocked(def, levels):
		return MutationNode.State.RESTING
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
	_show_pages()
	if _selected == null:
		_selected = _first_of_page()
	_show_detail()


## Known nodes, and as bare dots the ones right behind them. The rest of the web stays out
## of sight until it matters.
func _is_shown(def: MutationDef) -> bool:
	if def.dish_required != _page:
		return false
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
	_picture.id = def.id
	_picture.page = _page
	_picture.sealed = _is_sealed()
	_buy.visible = true
	_made_for.visible = false
	if _is_sealed():
		_show_sealed()
		return
	_badge.visible = false
	_made_for.visible = def.is_fork()
	_effect.text = ""
	_effect.visible = not def.is_fork()
	_cost.text = ""
	_title.text = tr(def.name_key())
	_description.text = tr(def.description_key())
	_badge.visible = def.is_rule()
	_badge_text.text = tr("WEB_FORK_BADGE" if def.is_fork() else "WEB_RULE_BADGE")
	_buy.text = "WEB_BUY"
	_level.text = tr("WEB_LEVEL").format({"level": node.level, "max": def.max_level})
	if def.is_fork():
		_show_fork(def, node, color)
		if node.state == MutationNode.State.RESTING or node.level > 0:
			return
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


## A page that is still sealed shows what waits there and what opens it.
func _show_sealed() -> void:
	var color: Color = Palette.mycelium(_page)
	var count: int = 0
	for def: MutationDef in MutationDefs.all():
		count += int(def.dish_required == _page)
	_arm.text = tr("WEB_LOCKED_BADGE")
	_arm.add_theme_color_override("font_color", color)
	_title.text = tr("WEB_PAGE_%d" % _page)
	_badge.visible = false
	_description.text = tr("PROMISE_%d" % _page)
	_level.text = ""
	_effect.text = Counted.text("WEB_LOCKED_COUNT", count)
	_cost.text = tr("WEB_LOCKED").format({"dish": _page})
	if not Platform.entitlements.is_full_game():
		_cost.text = tr("WEB_LOCKED_DEMO")
	_cost.add_theme_color_override("font_color", Palette.TEXT)
	_buy.visible = false
	_grow.theme_type_variation = &"PrimaryButton"


func _is_sealed() -> bool:
	return _page > _top_dish()


## A fork says what the other side is, and a resting side offers the turn.
func _show_fork(def: MutationDef, node: MutationNode, color: Color) -> void:
	var other: MutationDef = MutationDefs.by_id(def.other_side)
	_level.text = tr("WEB_FORK_OTHER").format({"name": tr(other.name_key())})
	_made_for.text = tr(def.made_for_key())
	_made_for.add_theme_color_override("font_color", color.lightened(0.3))
	if node.level > 0:
		_cost.text = tr("WEB_FORK_ACTIVE")
		_cost.add_theme_color_override("font_color", color)
	elif node.state == MutationNode.State.RESTING:
		_cost.text = tr("WEB_TURN_FREE")
		_cost.add_theme_color_override("font_color", Palette.TEXT)
		_buy.text = "WEB_TURN"
		_buy.disabled = false


func _on_node_pressed(def: MutationDef) -> void:
	_select(def)
	buy(def)


func _on_buy_pressed() -> void:
	if _selected != null:
		buy(_selected)
