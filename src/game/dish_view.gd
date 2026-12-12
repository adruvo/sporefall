class_name DishView
extends Control
## Shows one DishSim: uploads the grid buffers to two textures, lets the dish shader make
## them organic, and hosts the overlay with nodes, tips, spores and effects. Reads the
## sim, never changes it.

const SHADER: Shader = preload("res://src/game/dish.gdshader")
## The shader quad is this much larger than the grid (room for the rim shadow).
const QUAD_SCALE: float = 1.06

var sim: DishSim:
	set = set_sim
var shake_offset: Vector2 = Vector2.ZERO
## 0 to 1, the wave of light when the dish is consumed.
var takeover: float = 0.0
var dimmed: float = 0.0
var overlay: DishOverlay

var _surface: ColorRect
var _material: ShaderMaterial
var _image_a: Image
var _image_b: Image
var _texture_a: ImageTexture
var _texture_b: ImageTexture
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("noise_tex", _make_noise())
	_surface = ColorRect.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.material = _material
	add_child(_surface)
	overlay = DishOverlay.new()
	overlay.view = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	_apply_colors()
	Events.setting_changed.connect(_on_setting_changed)
	resized.connect(_layout)
	_layout()
	if sim != null:
		_upload(true)


func set_sim(value: DishSim) -> void:
	sim = value
	takeover = 0.0
	if overlay != null:
		overlay.reset()
	if is_node_ready() and sim != null:
		_upload(true)


func _process(delta: float) -> void:
	_time += delta
	if sim == null:
		return
	_upload(false)
	_surface.position = _quad_rect().position + shake_offset
	_material.set_shader_parameter("time", _time)
	@warning_ignore("integer_division")
	var birth: float = float(sim.ticks / DishGrid.BIRTH_TICKS) / 255.0
	_material.set_shader_parameter("birth_now", birth)
	_material.set_shader_parameter("lamp_angle", sim.threats.uv_angle)
	_material.set_shader_parameter("lamp_width", sim.spec.uv_width)
	_material.set_shader_parameter("takeover", takeover)
	_material.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	_material.set_shader_parameter("dim", dimmed)


## The square of the grid inside this control, in local pixels.
func dish_rect() -> Rect2:
	var side: float = maxf(minf(size.x, size.y) / QUAD_SCALE, 8.0)
	return Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))


func grid_to_local(grid_point: Vector2) -> Vector2:
	var rect: Rect2 = dish_rect()
	return rect.position + grid_point / float(DishGrid.SIZE) * rect.size.x + shake_offset


func local_to_grid(local_point: Vector2) -> Vector2:
	var rect: Rect2 = dish_rect()
	return (local_point - rect.position) / rect.size.x * float(DishGrid.SIZE)


## Pixels per grid cell.
func cell_size() -> float:
	return dish_rect().size.x / float(DishGrid.SIZE)


func _quad_rect() -> Rect2:
	var rect: Rect2 = dish_rect()
	return rect.grow(rect.size.x * (QUAD_SCALE - 1.0) * 0.5)


func _layout() -> void:
	var quad: Rect2 = _quad_rect()
	_surface.position = quad.position
	_surface.size = quad.size


func _upload(force: bool) -> void:
	var grid: DishGrid = sim.grid
	if not grid.dirty and not force:
		return
	grid.dirty = false
	if _image_a == null:
		_image_a = Image.create_from_data(
			DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_a
		)
		_image_b = Image.create_from_data(
			DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_b
		)
		_texture_a = ImageTexture.create_from_image(_image_a)
		_texture_b = ImageTexture.create_from_image(_image_b)
		_material.set_shader_parameter("state_a", _texture_a)
		_material.set_shader_parameter("state_b", _texture_b)
		return
	_image_a.set_data(DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_a)
	_image_b.set_data(DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_b)
	_texture_a.update(_image_a)
	_texture_b.update(_image_b)


func _apply_colors() -> void:
	_material.set_shader_parameter("col_myc", Palette.MYCELIUM)
	_material.set_shader_parameter("col_hot", Palette.MYCELIUM_HOT)
	_material.set_shader_parameter("col_rival", Palette.rival())
	_material.set_shader_parameter("col_anti", Palette.ANTIBIOTIC)
	_material.set_shader_parameter("col_symbiont", Palette.SYMBIONT)
	_material.set_shader_parameter("col_agar", Palette.AGAR)
	_material.set_shader_parameter("col_lamp", Palette.LAMP)


func _on_setting_changed(key: StringName) -> void:
	if key == &"color_safe" or key == &"":
		_apply_colors()


static func _make_noise() -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	noise.seed = 11
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	return texture
