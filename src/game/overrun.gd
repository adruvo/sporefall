class_name Overrun
extends ColorRect
## The colony on its way out of the lab, see overrun.gdshader. Runs once and then stays.

const SECONDS: float = 6.0

var progress: float = 0.0
var _time: float = 0.0
var _material: ShaderMaterial


static func create(at: Vector2, radius: float, area: Vector2) -> Overrun:
	var overrun: Overrun = Overrun.new()
	overrun._material = ShaderMaterial.new()
	overrun._material.shader = preload("res://src/game/overrun.gdshader")
	var material_made: ShaderMaterial = overrun._material
	material_made.set_shader_parameter("noise_tex", DishView.make_noise(0.02, 4))
	material_made.set_shader_parameter("col_myc", Palette.mycelium(DishDefs.DISH_LAB))
	material_made.set_shader_parameter("col_hot", Palette.mycelium_hot(DishDefs.DISH_LAB))
	material_made.set_shader_parameter("col_deep", Palette.mycelium_deep(DishDefs.DISH_LAB))
	material_made.set_shader_parameter("area", area)
	material_made.set_shader_parameter("dish_at", at)
	material_made.set_shader_parameter("dish_radius", radius)
	overrun.material = material_made
	return overrun


func _ready() -> void:
	name = "Overrun"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Juice.reduced_motion:
		progress = 1.0


func _process(delta: float) -> void:
	progress = minf(progress + delta / SECONDS, 1.0)
	_time += 0.0 if Juice.reduced_motion else delta
	_material.set_shader_parameter("progress", 1.0 - pow(1.0 - progress, 1.6))
	_material.set_shader_parameter("time", _time)
