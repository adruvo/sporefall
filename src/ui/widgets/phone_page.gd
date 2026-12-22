class_name PhonePage
extends Container
## A page on a phone: it fills the safe area and is drawn up to MAX_ZOOM times larger, so its
## words and buttons are made for a hand and not for a desk. On a desktop nothing changes: the
## page keeps its CenterContainer and its sizes.
##
##   var holder: Container = PhonePage.frame(self)   the page's centre, added to the screen
##   PhonePage.frame(self, true)                      on a phone the child fills the page
##   PhonePage.keep(content)                          a full rect node of a scene, in place
##   PhonePage.fill(scroll)                           a list that takes the height that is left
##   PhonePage.footer(column)                         hints and back: on a phone beside the title
##
## The page is laid out at its size divided by the zoom, then drawn larger. The zoom shrinks
## only as far as the page needs to fit, never below MIN_ZOOM. It may grow back a few times
## per size (words that wrap before they have a width ask for a lot of height at first), then
## it stays, so a page that wraps its words differently at another width cannot swing.

## About 34 px of text on a phone 1080 px high for the smallest text of the theme (24).
const MAX_ZOOM: float = 1.4
const MIN_ZOOM: float = 0.75
## A button a finger hits: 88 units drawn at the full zoom are about 48 dp.
const BUTTON_HEIGHT: float = 88.0
## Room kept above and below a focused row that a list scrolls to.
const FOCUS_MARGIN: float = 12.0
## Room kept over and under a page, so no title touches the edge of the screen.
const AIR: int = 14
## How often the zoom may grow again for one size of the page.
const MAX_RAISES: int = 4

var _zoom: float = MAX_ZOOM
var _sized_for: Vector2 = Vector2.ZERO
var _raises: int = 0
## AIR for a centred page; a page that fills the phone has it as margins.
var _air: float = 0.0


func _init() -> void:
	name = "PhonePage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## True where pages take their phone layout.
static func active() -> bool:
	return Mobile.is_phone()


## The centre of a page, already added to the screen: a CenterContainer inside the safe area
## on a desktop, and on a phone the same inside a PhonePage, so the panel in it may still pop
## (its own scale is free). With fill the phone gets a container whose child fills the whole
## page: a list then takes all the height, a row of cards all the width.
static func frame(screen: Control, fill: bool = false) -> Container:
	if not active():
		var center: CenterContainer = CenterContainer.new()
		SafeArea.keep(center)
		screen.add_child(center)
		return center
	var page: PhonePage = PhonePage.new()
	SafeArea.keep(page)
	screen.add_child(page)
	var holder: Container = MarginContainer.new() if fill else CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fill:
		for side: String in ["margin_top", "margin_bottom"]:
			holder.add_theme_constant_override(side, AIR)
	else:
		page._air = AIR
	page.add_child(holder)
	return holder


## For a full rect node that a scene already holds: SafeArea.keep on a desktop; on a phone it
## moves into a PhonePage at its place and fills it.
static func keep(content: Control) -> void:
	if not active():
		SafeArea.keep(content)
		return
	var parent: Node = content.get_parent()
	var page: PhonePage = PhonePage.new()
	parent.add_child(page)
	parent.move_child(page, content.get_index())
	content.reparent(page, false)
	content.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	SafeArea.keep(page)


## A list on a phone takes the height that is left instead of a fixed one, and the page keeps
## the focused row in sight: the follow of the ScrollContainer scrolls by a wrong amount on a
## zoomed page. It stays on all the same, without it keys and pads skip every row out of sight.
static func fill(scroll: ScrollContainer) -> void:
	if not active():
		return
	scroll.custom_minimum_size.y = 0.0
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true


## The row of the hints and the back button. Under the page on a desktop; on a phone it is the
## top row, with the first child of the column (the title) moved into it, so the list below
## keeps the height and the way back is where a phone has it.
static func footer(column: VBoxContainer) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	if not active():
		return row
	var title: Control = column.get_child(0)
	column.move_child(row, 0)
	title.reparent(row, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


## A button tall enough for a finger on a phone. Desktop sizes stay.
static func touch(button: Control) -> void:
	if active():
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, BUTTON_HEIGHT)


## How much larger the page is drawn now.
func zoom() -> float:
	return _zoom


## The size the page is laid out at.
func room() -> Vector2:
	return size / _zoom


func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_sort()


func _sort() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if size != _sized_for:
		_sized_for = size
		_raises = 0
	var fits: float = MAX_ZOOM
	for child: Node in get_children():
		if child is Control and (child as Control).visible:
			var need: Vector2 = (child as Control).get_combined_minimum_size()
			if need.x > 0.0:
				fits = minf(fits, size.x / need.x)
			if need.y > 0.0:
				fits = minf(fits, size.y / (need.y + 2.0 * _air))
	fits = maxf(fits, MIN_ZOOM)
	if fits < _zoom:
		_zoom = fits
	elif fits > _zoom + 0.001 and _raises < MAX_RAISES:
		_raises += 1
		_zoom = fits
	for child: Node in get_children():
		if child is Control:
			var control: Control = child
			fit_child_in_rect(control, Rect2(Vector2.ZERO, room()))
			control.position *= _zoom
			control.scale = Vector2(_zoom, _zoom)


func _on_focus_changed(control: Control) -> void:
	if control == null or not is_ancestor_of(control):
		return
	var node: Node = control.get_parent()
	while node != self:
		if node is ScrollContainer:
			var scroll: ScrollContainer = node
			_show(control, scroll, scroll.scroll_vertical)
			return
		node = node.get_parent()


## Scrolls the list from where it stood (before its own follow moved it) just so far that the
## whole control is in sight.
func _show(control: Control, scroll: ScrollContainer, from: int) -> void:
	await get_tree().process_frame
	if not is_instance_valid(control) or not is_instance_valid(scroll):
		return
	if not scroll.is_ancestor_of(control) or not scroll.is_inside_tree():
		return
	var rows: Control = scroll.get_child(0)
	# Measured inside the list, so neither the zoom nor the scroll matters.
	var local: Transform2D = (
		rows.get_global_transform().affine_inverse() * control.get_global_transform()
	)
	var top: float = local.origin.y - FOCUS_MARGIN
	var bottom: float = local.origin.y + control.size.y + FOCUS_MARGIN
	var target: int = from
	if top < float(from):
		target = floori(top)
	elif bottom > float(from) + scroll.size.y:
		target = ceili(bottom - scroll.size.y)
	scroll.scroll_vertical = target
