class_name Backdrop
extends Control
## The laboratory around the dish: the bench with its light, the things on it, the
## instruments that answer the run and spores that drift through the air. Purely decorative;
## the air stands still with reduced motion and is left out with simple graphics.
##
## The bench hardly ever changes but costs hundreds of draw calls, so it is painted into a
## picture of its own and again only when the dish, the size or the light has changed.

const BENCH: Shader = preload("res://src/ui/lab/bench.gdshader")
const MOTES: int = 46
## The motes drift less than a pixel in this time.
const AIR_SECONDS: float = 1.0 / 30.0
## Change of the glow that is worth a new picture.
const GLOW_STEP: float = 0.012
const GLOW_STEP_SIMPLE: float = 0.08

## True where text and buttons stand on the left of the dish.
@export var bare: bool = false

## Which dish stands on the bench, it tints the light in the room.
var dish: int = 0:
	set(value):
		dish = value
		if is_node_ready():
			_apply()
## 0 to 1, how much light the colony throws on the bench.
var glow: float = 0.0
## The run the instruments answer to. Without one they idle.
var sim: DishSim:
	set(value):
		sim = value
		if _machines != null:
			_machines.sim = value

var _time: float = 0.0
var _air_wait: float = 0.0
var _canvas: SubViewport
var _picture: TextureRect
var _painted_glow: float = -1.0
var _bench: ColorRect
var _material: ShaderMaterial
var _props: LabProps
var _solids: LabSolids
var _machines: LabMachines
var _front: LabSolids
var _air: Control
var _dish_at: Vector2 = Vector2.ZERO
var _dish_radius: float = 0.0
var _motes: PackedVector3Array = PackedVector3Array()
var _glow: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = BENCH
	_material.set_shader_parameter("grain_tex", Grain.pattern(0.03, 4))
	_bench = ColorRect.new()
	_bench.material = _material
	_props = LabProps.new()
	_props.bare = bare
	_solids = LabSolids.new()
	_solids.bare = bare
	_front = LabSolids.new()
	_front.bare = bare
	_front.front = true
	_machines = LabMachines.new()
	_machines.bare = bare
	_machines.sim = sim
	_air = Control.new()
	_air.draw.connect(_draw_air)
	_canvas = SubViewport.new()
	_canvas.disable_3d = true
	_canvas.gui_disable_input = true
	_canvas.size_2d_override_stretch = true
	_canvas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_canvas)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture = _canvas.get_texture()
	# The things on the bench are the longest drawing of a new screen, they get its second frame.
	_props.hide()
	_solids.hide()
	for layer: Control in [_bench, _props, _solids]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas.add_child(layer)
	for layer: Control in [_picture, _machines, _front, _air]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	for index: int in MOTES:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	_glow = GradientTexture2D.new()
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.3, Color(1.0, 1.0, 1.0, 0.4))
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	resized.connect(_apply)
	_apply()


## Where the dish stands, so the light pool and the drafting ring sit around it.
func place_dish(at: Vector2, radius: float) -> void:
	if at.distance_to(_dish_at) < 1.0 and absf(radius - _dish_radius) < 1.0:
		return
	_dish_at = at
	_dish_radius = radius
	_apply()


func _process(delta: float) -> void:
	if not _props.visible:
		_props.show()
		_solids.show()
		_paint()
	var step: float = GLOW_STEP_SIMPLE if Juice.simple_effects else GLOW_STEP
	if absf(glow - _painted_glow) > step:
		_paint()
	_air.visible = not Juice.simple_effects
	if Juice.reduced_motion or not _air.visible:
		return
	_time += delta
	_air_wait += delta
	if _air_wait >= AIR_SECONDS:
		_air_wait = 0.0
		_air.queue_redraw()


func _apply() -> void:
	# As many pixels as the picture covers on the screen, or it would look soft.
	var zoom: Vector2 = get_viewport().get_final_transform().get_scale()
	var pixels: Vector2i = Vector2i((size * zoom).ceil())
	_canvas.size = pixels.clamp(Vector2i(2, 2), Vector2i(4096, 4096))
	_canvas.size_2d_override = Vector2i(size.max(Vector2(2.0, 2.0)))
	_bench.size = size
	_props.size = size
	_solids.size = size
	var at: Vector2 = _dish_at if _dish_radius > 0.0 else size * 0.5
	var radius: float = _dish_radius if _dish_radius > 0.0 else size.y * 0.45
	_material.set_shader_parameter("style", dish)
	_material.set_shader_parameter("quiet", 1.0 if bare else 0.0)
	_material.set_shader_parameter("area", size)
	_material.set_shader_parameter("dish_at", at)
	_material.set_shader_parameter("dish_radius", radius)
	_material.set_shader_parameter("col_room", Palette.room(dish))
	_material.set_shader_parameter("col_light", Palette.light(dish))
	_material.set_shader_parameter("col_glow", Palette.mycelium(dish))
	_props.show_for(dish, at, radius)
	_solids.show_for(dish, at, radius)
	_machines.show_for(dish, at, radius)
	_front.show_for(dish, at, radius)
	_paint()


func _paint() -> void:
	_painted_glow = glow
	_material.set_shader_parameter("glow", glow)
	_canvas.render_target_update_mode = SubViewport.UPDATE_ONCE


## Spores rise in the warm light, near ones large and soft, far ones small and sharp.
func _draw_air() -> void:
	for index: int in _motes.size():
		var mote: Vector3 = _motes[index]
		var near: float = mote.z
		var rise: float = fposmod(mote.y - _time * (0.006 + 0.014 * near), 1.0)
		var sway: float = sin(_time * 0.35 + float(index) * 1.9) * 0.012
		var at: Vector2 = Vector2((mote.x + sway) * size.x, (rise * 1.1 - 0.05) * size.y)
		# Never amber: that is the color of food, and the player would reach for it.
		var color: Color = Palette.mycelium(dish) if index % 3 == 0 else Palette.glass(dish)
		var fade: float = smoothstep(0.0, 0.15, rise) * smoothstep(1.0, 0.8, rise)
		var radius: float = lerpf(3.0, 26.0, near * near * near)
		var alpha: float = lerpf(0.5, 0.09, near) * fade
		var rect: Rect2 = Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
		_air.draw_texture_rect(_glow, rect, false, Color(color, alpha))
