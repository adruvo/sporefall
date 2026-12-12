class_name MutationNode
extends Button
## One node of the mutation web: a round (stat) or six sided (rule) button that draws its
## arm color, a pictogram, level pips and its state.

enum State { HIDDEN, LOCKED, TOO_EXPENSIVE, AFFORDABLE, MAXED }

const NODE_SIZE: float = 92.0

var def: MutationDef
var level: int = 0
var state: State = State.HIDDEN

var _time: float = 0.0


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


func set_state(new_level: int, new_state: State) -> void:
	level = new_level
	state = new_state
	queue_redraw()


func _process(delta: float) -> void:
	if state == State.AFFORDABLE and not Juice.reduced_motion:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = size.x * 0.4
	var arm: Color = Palette.arm(def.arm)
	var known: bool = state != State.HIDDEN and state != State.LOCKED
	var owned: bool = level > 0
	var fill: Color = Palette.SURFACE_RAISED
	var edge: Color = Palette.OUTLINE
	if owned:
		fill = arm.darkened(0.62)
		edge = arm
	elif state == State.AFFORDABLE:
		edge = arm.lerp(Color.WHITE, 0.25 + 0.25 * sin(_time * 4.0))
	elif state == State.TOO_EXPENSIVE:
		edge = arm.darkened(0.35)
	var shape: PackedVector2Array = _shape(center, radius)
	if state == State.AFFORDABLE or state == State.MAXED:
		draw_circle(center, radius * 1.25, Color(arm, 0.14), true, -1.0, true)
	draw_colored_polygon(shape, fill)
	draw_polyline(shape + PackedVector2Array([shape[0]]), edge, 4.0 if owned else 3.0, true)
	if known:
		var ink: Color = Palette.TEXT if owned else arm.lerp(Palette.TEXT_DIM, 0.4)
		_pictogram(center, radius * 0.5, ink)
		_pips(center, radius, arm)
	else:
		draw_circle(center, radius * 0.14, Palette.OUTLINE_BRIGHT, true, -1.0, true)
	if has_focus():
		draw_arc(center, radius * 1.3, 0.0, TAU, 40, Color.WHITE, 4.0, true)


func _shape(center: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var corners: int = 6 if def.is_rule() else 28
	for corner: int in corners:
		var angle: float = TAU * float(corner) / float(corners) + PI / 6.0
		points.append(center + Vector2.RIGHT.rotated(angle) * radius)
	return points


func _pips(center: Vector2, radius: float, color: Color) -> void:
	if def.max_level <= 1:
		return
	var spread: float = 0.42
	for pip: int in def.max_level:
		var angle: float = PI * 0.5 + (float(pip) - float(def.max_level - 1) * 0.5) * spread
		var at: Vector2 = center + Vector2.RIGHT.rotated(angle) * radius * 1.02
		draw_circle(at, 7.0, Palette.BACKGROUND_DEEP, true, -1.0, true)
		draw_circle(at, 5.0, color if pip < level else Palette.OUTLINE, true, -1.0, true)


## A small drawing per arm, so the web reads without text.
func _pictogram(center: Vector2, reach: float, ink: Color) -> void:
	match def.arm:
		MutationDef.Arm.GROWTH:
			var foot: Vector2 = center + Vector2(0.0, reach)
			draw_line(foot, center, ink, 4.0, true)
			draw_line(center, center + Vector2(-reach * 0.8, -reach), ink, 4.0, true)
			draw_line(center, center + Vector2(reach * 0.8, -reach), ink, 4.0, true)
		MutationDef.Arm.FEEDING:
			draw_circle(center, reach * 0.55, ink, true, -1.0, true)
			draw_arc(center, reach, 0.0, TAU, 24, ink, 3.0, true)
		MutationDef.Arm.SPORES:
			for dot: int in 5:
				var out: Vector2 = Vector2.UP.rotated(TAU * float(dot) / 5.0) * reach
				draw_circle(center + out, reach * 0.24, ink, true, -1.0, true)
			draw_circle(center, reach * 0.3, ink, true, -1.0, true)
		MutationDef.Arm.WAR:
			for spike: int in 4:
				var out: Vector2 = Vector2.UP.rotated(TAU * float(spike) / 4.0 + PI / 4.0) * reach
				draw_line(center - out, center + out, ink, 4.0, true)
		MutationDef.Arm.CONTROL:
			draw_arc(center, reach, 0.0, TAU, 24, ink, 3.0, true)
			draw_line(
				center - Vector2(reach * 1.3, 0.0), center + Vector2(reach * 1.3, 0.0), ink, 3.0
			)
			draw_line(
				center - Vector2(0.0, reach * 1.3), center + Vector2(0.0, reach * 1.3), ink, 3.0
			)
