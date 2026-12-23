class_name MutationNode
extends Button
## One node of the mutation web: a round (stat) or six sided (rule) button that draws its
## arm color, an icon, level pips and its state. RESTING is the other side of a grown fork.

enum State { HIDDEN, LOCKED, TOO_EXPENSIVE, AFFORDABLE, MAXED, RESTING }

const NODE_SIZE: float = 92.0
const BEAD: Shader = preload("res://src/game/bead.gdshader")
## Half of the picture of a bead against its radius: room for its shadow and its glow.
const BEAD_ROOM: float = 1.7
const PRICE_SIZE: int = 26
## A fingertip hits a node also next to its rim.
const TOUCH_REACH: float = 66.0

var def: MutationDef
var level: int = 0
var state: State = State.HIDDEN
## Price of the next level, drawn under the node. 0 hides it.
var cost: int = 0

var _time: float = 0.0
## 1 right after a purchase, fades to 0: the node swells and sends out a ring.
var _joy: float = 0.0
var _bead: ColorRect
var _glass: ShaderMaterial


func _ready() -> void:
	custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	size = Vector2(NODE_SIZE, NODE_SIZE)
	pivot_offset = size * 0.5
	focus_mode = Control.FOCUS_ALL
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for style: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(style, empty)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## The body of the node, below the icon.
func _show_bead(center: Vector2, radius: float, color: Color, glow: float, ring: float) -> void:
	if _bead == null:
		_glass = ShaderMaterial.new()
		_glass.shader = BEAD
		_glass.set_shader_parameter("grain_tex", Grain.pattern(0.03, 4))
		_glass.set_shader_parameter("six", 1.0 if def.is_rule() else 0.0)
		_bead = ColorRect.new()
		_bead.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bead.show_behind_parent = true
		_bead.material = _glass
		add_child(_bead)
	var reach: float = radius * BEAD_ROOM
	_bead.show()
	_bead.position = center - Vector2(reach, reach)
	_bead.size = Vector2(reach, reach) * 2.0
	_glass.set_shader_parameter("radius", radius)
	_glass.set_shader_parameter("reach", reach)
	_glass.set_shader_parameter("tint", color)
	_glass.set_shader_parameter("glow", glow)
	_glass.set_shader_parameter("ring", ring)


func set_state(new_level: int, new_state: State) -> void:
	level = new_level
	state = new_state
	# Unknown nodes are a promise, not something to visit.
	focus_mode = Control.FOCUS_ALL if is_known() else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if is_known() else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func is_known() -> bool:
	return state != State.HIDDEN and state != State.LOCKED


func celebrate() -> void:
	_joy = 0.0 if Juice.reduced_motion else 1.0


func _process(delta: float) -> void:
	if _joy > 0.0:
		_joy = maxf(_joy - delta * 2.0, 0.0)
		queue_redraw()
	if state == State.AFFORDABLE and not Juice.reduced_motion:
		_time += delta
		queue_redraw()


func _has_point(point: Vector2) -> bool:
	if Mobile.is_phone():
		return point.distance_to(size * 0.5) < TOUCH_REACH
	return Rect2(Vector2.ZERO, size).has_point(point)


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = size.x * 0.4 * (1.0 + 0.25 * _joy * _joy)
	var arm: Color = Palette.arm(def.arm)
	if not is_known():
		if _bead != null:
			_bead.hide()
		draw_circle(center, radius * 0.28, Palette.SURFACE_RAISED, true, -1.0, true)
		draw_arc(center, radius * 0.28, 0.0, TAU, 24, Palette.OUTLINE_BRIGHT, 2.5, true)
		return
	var owned: bool = level > 0
	var glow: float = 0.0
	var ring: float = 0.1
	if owned:
		glow = 1.0 if state != State.RESTING else 0.15
		ring = 1.0 if state != State.RESTING else 0.3
	elif state == State.AFFORDABLE:
		glow = 0.4 + 0.12 * sin(_time * 2.2)
		ring = 0.75
	_show_bead(center, radius, arm, glow, ring)
	var ink: Color = Palette.TEXT if owned else arm.lerp(Palette.TEXT_DIM, 0.4)
	if state == State.RESTING:
		ink = arm.darkened(0.35)
	MutationIcons.draw(self, def.id, center, radius * 0.52, ink)
	_pips(center, radius, arm)
	_price(center, radius)
	if _joy > 0.0:
		var reach: float = radius * lerpf(3.2, 1.2, _joy)
		draw_arc(center, reach, 0.0, TAU, 48, Color(arm.lightened(0.4), _joy), 6.0, true)
		for spark: int in 10:
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(spark) / 10.0 + 0.3)
			var at: Vector2 = center + out * radius * lerpf(2.6, 1.0, _joy * _joy)
			draw_circle(at, 6.0 * _joy, arm.lightened(0.6), true, -1.0, true)
	if has_focus():
		draw_arc(center, radius * 1.3, 0.0, TAU, 40, Color.WHITE, 4.0, true)


func _price(center: Vector2, radius: float) -> void:
	if cost <= 0 or state == State.RESTING:
		return
	var font: Font = get_theme_font("font")
	var text: String = str(cost)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_SIZE).x
	# Above the growth arm, because below its first node sits the spore.
	var drop: float = radius * 1.3 + 24.0
	if def.arm == MutationDef.Arm.GROWTH and def.dish_required == 0:
		drop = -radius * 1.3 - 6.0
	var at: Vector2 = center + Vector2(-width * 0.5, drop)
	var color: Color = Palette.nutrient() if state == State.AFFORDABLE else Palette.TEXT_DIM
	draw_string_outline(
		font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_SIZE, 10, Palette.BACKGROUND_DEEP
	)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_SIZE, color)


func _pips(center: Vector2, radius: float, color: Color) -> void:
	if def.max_level <= 1:
		return
	var spread: float = 0.42
	for pip: int in def.max_level:
		var angle: float = PI * 0.5 + (float(def.max_level - 1) * 0.5 - float(pip)) * spread
		var at: Vector2 = center + Vector2.RIGHT.rotated(angle) * radius * 1.02
		draw_circle(at, 7.0, Palette.BACKGROUND_DEEP, true, -1.0, true)
		draw_circle(at, 5.0, color if pip < level else Palette.OUTLINE, true, -1.0, true)
