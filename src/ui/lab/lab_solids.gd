class_name LabSolids
extends Control
## The solid bodies of the things on the bench: cases, bezels, rods, bolts, bowls and glass,
## each one a part with a round edge and its own shadow (solid.gdshader). What moves inside
## them is drawn by LabMachines. The bodies stand still and are painted into the picture of the
## bench; the glass in front of the moving parts is a second LabSolids with front on.

enum Stuff { PAINT, METAL, WOOD, GLASS, RUBBER, PAPER }

const SHADER: Shader = preload("res://src/ui/lab/solid.gdshader")
const BOX: int = 0
const DISC: int = 1
const RING: int = 2
const BRASS: Color = Color("b98a3c")
const STEEL: Color = Color("93a3a8")
const DARK: Color = Color("15191b")

var dish: int = 0
var dish_at: Vector2 = Vector2(960.0, 540.0)
var dish_radius: float = 480.0
var bare: bool = false
var front: bool = false

var _grain: Texture2D
var _count: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(new_dish: int, at: Vector2, radius: float) -> void:
	dish = new_dish
	dish_at = at
	dish_radius = radius
	_count = 0
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var left: Vector2 = LabProps.spot(-1, size, dish_at, dish_radius)
	var right: Vector2 = LabProps.spot(1, size, dish_at, dish_radius)
	match dish:
		DishDefs.DISH_AGAR:
			_recorder(left)
			_burner(right)
		DishDefs.DISH_UV:
			_tubes()
			_gauge(right, Color("3a2f63"), Color("8d7fc4"))
		DishDefs.DISH_COLD:
			_thermometer(left)
			_gauge(right, Color("3f5a6a"), STEEL)
		DishDefs.DISH_REACTOR:
			_flask(left)
			_pump(right)
		DishDefs.DISH_BLOOD:
			_monitor(left)
			_syringes(right)
		DishDefs.DISH_LAB:
			_beacon(left)
			_fuse_box(right)
	if not front:
		_things()


## Adds one part. bevel is how wide its edge is rounded: as wide as the part itself makes a
## ball or a rod out of it.
func part(
	shape: int, stuff: Stuff, at: Vector2, half: Vector2, color: Color, bevel: float
) -> ShaderMaterial:
	if _grain == null:
		_grain = Grain.pattern(0.03, 4)
	var material_of: ShaderMaterial = ShaderMaterial.new()
	material_of.shader = SHADER
	var values: Dictionary[String, Variant] = {
		"grain_tex": _grain,
		"shape": shape,
		"stuff": stuff,
		"extent": half,
		"corner": minf(minf(half.x, half.y), maxf(bevel, 6.0)),
		"bevel": bevel,
		"tint": color,
		"light": Palette.light(dish).lerp(Color.WHITE, 0.35),
		"spill": Palette.mycelium(dish),
		"spill_from": (dish_at - at).normalized(),
		"wear": [0.4, 0.3, 0.35, 0.6, 0.2, 0.95][dish],
		"seed": float(_count % 17),
	}
	for key: String in values:
		material_of.set_shader_parameter(key, values[key])
	_count += 1
	var quad: ColorRect = ColorRect.new()
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quad.material = material_of
	add_child(quad)
	_fit(quad, material_of, at, half, 14.0)
	return material_of


## A part that lies flat on another one throws only a short shadow.
func flat(
	shape: int, stuff: Stuff, at: Vector2, half: Vector2, color: Color, bevel: float
) -> ShaderMaterial:
	var made: ShaderMaterial = part(shape, stuff, at, half, color, bevel)
	var quad: ColorRect = get_child(get_child_count() - 1)
	_fit(quad, made, at, half, 4.0)
	return made


## A recess: the light falls on its far side.
func hollow(at: Vector2, half: Vector2, color: Color, bevel: float, shape: int = BOX) -> void:
	var made: ShaderMaterial = part(shape, Stuff.RUBBER, at, half, color, bevel)
	made.set_shader_parameter("sunk", 1.0)
	made.set_shader_parameter("drop", 0.0)


func ring(stuff: Stuff, at: Vector2, radius: float, thick: float, color: Color) -> void:
	var made: ShaderMaterial = flat(RING, stuff, at, Vector2(radius, radius), color, thick)
	made.set_shader_parameter("thick", thick)


func _fit(
	quad: ColorRect, material_of: ShaderMaterial, at: Vector2, half: Vector2, drop: float
) -> void:
	var margin: float = drop * 2.6 + 2.0
	material_of.set_shader_parameter("drop", drop)
	material_of.set_shader_parameter("margin", margin)
	quad.position = at - half - Vector2(margin, margin)
	quad.size = (half + Vector2(margin, margin)) * 2.0


func _screws(at: Vector2, half: Vector2, color: Color) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		flat(DISC, Stuff.METAL, at + corner * half, Vector2(7.0, 7.0), color, 6.0)


func _glass(shape: int, at: Vector2, half: Vector2, color: Color, bevel: float) -> void:
	var made: ShaderMaterial = part(shape, Stuff.GLASS, at, half, color, bevel)
	made.set_shader_parameter("drop", 0.0)


func _recorder(at: Vector2) -> void:
	if bare:
		return
	var paper: Vector2 = at + Vector2(0.0, -3.0)
	if front:
		_glass(BOX, paper, Vector2(143.0, 67.0), Color(0.75, 0.85, 0.8), 14.0)
		return
	part(BOX, Stuff.WOOD, at, Vector2(172.0, 98.0), Color("7a4c28"), 18.0)
	hollow(paper, Vector2(147.0, 71.0), Color("1a120b"), 9.0)
	flat(BOX, Stuff.PAPER, paper, Vector2(130.0, 64.0), Color("c9bd9c"), 5.0)
	for side: float in [-1.0, 1.0]:
		flat(BOX, Stuff.METAL, paper + Vector2(side * 133.0, 0.0), Vector2(9.0, 66.0), BRASS, 9.0)
	flat(BOX, Stuff.METAL, at + Vector2(0.0, 82.0), Vector2(34.0, 8.0), BRASS, 3.0)
	_screws(at, Vector2(158.0, 84.0), BRASS)


func _burner(at: Vector2) -> void:
	var bowl: Vector2 = at + Vector2(0.0, 42.0)
	if front:
		_glass(DISC, bowl, Vector2(64.0, 64.0), Color("a8e2f0"), 64.0)
		return
	part(DISC, Stuff.WOOD, bowl + Vector2(0.0, 6.0), Vector2(84.0, 84.0), Color("4a2c18"), 12.0)
	part(DISC, Stuff.RUBBER, bowl, Vector2(60.0, 60.0), Color("2b6c80"), 50.0)
	part(BOX, Stuff.METAL, at + Vector2(0.0, -16.0), Vector2(23.0, 11.0), BRASS, 10.0)
	part(BOX, Stuff.METAL, at + Vector2(0.0, -29.0), Vector2(14.0, 8.0), BRASS, 7.0)


func _tubes() -> void:
	for side: float in [-1.0, 1.0]:
		if bare and side < 0.0:
			continue
		var at: Vector2 = dish_at + Vector2(side * (dish_radius + 74.0), 60.0)
		if front:
			_glass(BOX, at, Vector2(16.0, 306.0), Color("d9ccff"), 16.0)
			continue
		part(BOX, Stuff.PAINT, at, Vector2(36.0, 348.0), Color("4a3d7c"), 13.0)
		hollow(at, Vector2(25.0, 312.0), Color("a59ccf"), 22.0)
		for end: float in [-1.0, 1.0]:
			flat(BOX, Stuff.METAL, at + Vector2(0.0, end * 304.0), Vector2(19.0, 17.0), STEEL, 13.0)
			flat(DISC, Stuff.METAL, at + Vector2(0.0, end * 332.0), Vector2(6.0, 6.0), STEEL, 6.0)


func _gauge(at: Vector2, color: Color, bezel: Color) -> void:
	if front:
		_glass(DISC, at, Vector2(79.0, 79.0), Color(0.86, 0.94, 1.0), 72.0)
		return
	part(BOX, Stuff.PAINT, at, Vector2(116.0, 108.0), color, 16.0)
	_screws(at, Vector2(98.0, 90.0), STEEL)
	hollow(at, Vector2(86.0, 86.0), DARK, 12.0, DISC)
	flat(DISC, Stuff.PAPER, at, Vector2(78.0, 78.0), Color("d2cbb4"), 6.0)
	ring(Stuff.METAL, at, 95.0, 9.0, bezel)


func _thermometer(at: Vector2) -> void:
	if bare:
		return
	var bulb: Vector2 = at + Vector2(0.0, 92.0)
	if front:
		_glass(BOX, at + Vector2(0.0, -16.0), Vector2(13.0, 100.0), Color("d6efff"), 13.0)
		_glass(DISC, bulb, Vector2(27.0, 27.0), Color("d6efff"), 27.0)
		return
	part(BOX, Stuff.PAINT, at, Vector2(62.0, 136.0), Color("4b7085"), 15.0)
	hollow(at + Vector2(0.0, -16.0), Vector2(17.0, 104.0), DARK, 12.0)
	hollow(bulb, Vector2(31.0, 31.0), DARK, 14.0, DISC)
	for clamp_at: float in [-86.0, 46.0]:
		flat(BOX, Stuff.METAL, at + Vector2(0.0, clamp_at), Vector2(27.0, 7.0), STEEL, 6.0)
	_screws(at, Vector2(48.0, 122.0), STEEL)


func _flask(at: Vector2) -> void:
	if bare:
		return
	var middle: Vector2 = at + Vector2(0.0, 30.0)
	if front:
		_glass(BOX, at + Vector2(0.0, -92.0), Vector2(26.0, 40.0), Color("ffe0a8"), 24.0)
		_glass(DISC, middle, Vector2(102.0, 102.0), Color("ffe0a8"), 100.0)
		_glass(BOX, at + Vector2(0.0, -130.0), Vector2(35.0, 8.0), Color("fff0cc"), 8.0)
		return
	part(DISC, Stuff.METAL, middle + Vector2(0.0, 8.0), Vector2(116.0, 116.0), STEEL, 10.0)
	hollow(middle + Vector2(0.0, 4.0), Vector2(104.0, 104.0), Color("231407"), 20.0, DISC)
	part(BOX, Stuff.RUBBER, at + Vector2(0.0, -86.0), Vector2(24.0, 42.0), Color("2c1a0a"), 22.0)


func _pump(at: Vector2) -> void:
	if front:
		part(DISC, Stuff.METAL, at, Vector2(27.0, 27.0), BRASS.lightened(0.15), 20.0)
		flat(DISC, Stuff.METAL, at, Vector2(11.0, 11.0), Color("5c4524"), 8.0)
		return
	part(DISC, Stuff.PAINT, at, Vector2(122.0, 122.0), Color("8a5a20"), 14.0)
	hollow(at, Vector2(91.0, 91.0), Color("20130a"), 14.0, DISC)
	ring(Stuff.METAL, at, 112.0, 11.0, BRASS)
	for bolt: int in 8:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(bolt) / 8.0 + 0.2)
		flat(DISC, Stuff.METAL, at + out * 101.0, Vector2(8.0, 8.0), Color("d8b070"), 7.0)


func _monitor(at: Vector2) -> void:
	if bare:
		return
	var screen: Vector2 = at + Vector2(0.0, -10.0)
	if front:
		_glass(BOX, screen, Vector2(149.0, 68.0), Color("bfe8d8"), 26.0)
		return
	part(BOX, Stuff.PAINT, at, Vector2(172.0, 103.0), Color("767d82"), 20.0)
	hollow(screen, Vector2(153.0, 72.0), Color("06120d"), 14.0)
	for knob: int in 3:
		var spot: Vector2 = Vector2(at.x + 125.0 - 34.0 * float(knob), at.y + 79.0)
		flat(DISC, Stuff.RUBBER, spot, Vector2(12.0, 12.0), Color("2b3034"), 9.0)
	flat(DISC, Stuff.METAL, at + Vector2(-125.0, 79.0), Vector2(12.0, 12.0), STEEL, 5.0)


func _syringes(at: Vector2) -> void:
	var corner: Vector2 = at - Vector2(160.0, 104.0)
	if front:
		for index: int in 3:
			var from: Vector2 = corner + Vector2(44.0, 48.0 + 56.0 * float(index))
			_glass(BOX, from + Vector2(76.0, 0.0), Vector2(78.0, 15.0), Color("dff2f4"), 14.0)
		return
	part(BOX, Stuff.METAL, at, Vector2(166.0, 110.0), STEEL, 12.0)
	hollow(at, Vector2(149.0, 93.0), Color("3b4448"), 12.0)
	for index: int in 3:
		var from: Vector2 = corner + Vector2(44.0, 48.0 + 56.0 * float(index))
		part(
			BOX, Stuff.RUBBER, from + Vector2(76.0, 0.0), Vector2(77.0, 14.0), Color("2a3134"), 13.0
		)
		flat(BOX, Stuff.METAL, from + Vector2(-20.0, 0.0), Vector2(4.0, 16.0), STEEL, 4.0)
		flat(BOX, Stuff.METAL, from + Vector2(160.0, 0.0), Vector2(9.0, 7.0), STEEL, 6.0)


func _beacon(at: Vector2) -> void:
	if bare:
		return
	if front:
		_glass(DISC, at, Vector2(60.0, 60.0), Color("ff9a80"), 58.0)
		return
	part(DISC, Stuff.PAINT, at, Vector2(86.0, 86.0), Color("6d6a52"), 16.0)
	for bolt: int in 6:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(bolt) / 6.0)
		flat(DISC, Stuff.METAL, at + out * 71.0, Vector2(7.0, 7.0), STEEL, 6.0)
	hollow(at, Vector2(58.0, 58.0), Color("4a1710"), 12.0, DISC)
	ring(Stuff.METAL, at, 65.0, 5.0, STEEL)


func _fuse_box(at: Vector2) -> void:
	if front:
		return
	part(BOX, Stuff.PAINT, at, Vector2(161.0, 107.0), Color("7d7550"), 15.0)
	_screws(at, Vector2(145.0, 91.0), STEEL)
	for line: int in 3:
		var middle: Vector2 = Vector2(at.x - 92.0 + 92.0 * float(line), at.y - 14.0)
		flat(BOX, Stuff.METAL, middle, Vector2(33.0, 61.0), Color("6d6a58"), 5.0)
		hollow(middle, Vector2(26.0, 54.0), Color("0c0c0a"), 8.0)
		flat(DISC, Stuff.METAL, middle + Vector2(0.0, 80.0), Vector2(16.0, 16.0), STEEL, 6.0)


## What only lies there, with a body: dishes, goggles, a bowl and the bolts of a floor.
func _things() -> void:
	match dish:
		DishDefs.DISH_AGAR:
			_small_dish(Vector2(size.x - 40.0, size.y + 10.0), 190.0, 8)
			_small_dish(Vector2(size.x - 58.0, size.y - 16.0), 190.0, 10)
			_small_dish(Vector2(size.x * 0.5 - dish_radius - 190.0, -80.0), 170.0, 5)
		DishDefs.DISH_UV:
			if not bare:
				_goggles(Vector2(150.0, size.y - 60.0))
		DishDefs.DISH_REACTOR:
			for bolt: Vector2 in [
				Vector2(30.0, size.y - 30.0),
				Vector2(size.x - 30.0, size.y - 30.0),
				Vector2(size.x - 30.0, 30.0)
			]:
				part(DISC, Stuff.METAL, bolt, Vector2(20.0, 20.0), Color("b08a54"), 13.0)
				flat(DISC, Stuff.METAL, bolt, Vector2(9.0, 9.0), Color("6a5230"), 4.0)
		DishDefs.DISH_BLOOD:
			var bowl: Vector2 = Vector2(size.x - 20.0, size.y + 10.0)
			part(DISC, Stuff.METAL, bowl, Vector2(152.0, 152.0), STEEL, 12.0)
			hollow(bowl, Vector2(138.0, 138.0), STEEL.darkened(0.3), 60.0, DISC)
			flat(DISC, Stuff.RUBBER, bowl, Vector2(100.0, 100.0), Color("6a0a18"), 12.0)
		DishDefs.DISH_LAB:
			_small_dish(Vector2(size.x + 20.0, size.y + 20.0), 180.0, 8)


func _small_dish(at: Vector2, radius: float, seed_value: int) -> void:
	var life: Color = Palette.mycelium(dish)
	part(DISC, Stuff.RUBBER, at, Vector2(radius, radius), Palette.agar(dish), 16.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for index: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
		var from: Vector2 = at + out * radius * rng.randf_range(0.1, 0.65)
		var reach: float = radius * rng.randf_range(0.05, 0.16)
		flat(DISC, Stuff.RUBBER, from, Vector2(reach, reach), life.darkened(0.45), reach)
	var made: ShaderMaterial = part(
		RING, Stuff.GLASS, at, Vector2(radius + 4.0, radius + 4.0), Palette.glass(dish), 8.0
	)
	made.set_shader_parameter("thick", 8.0)
	made.set_shader_parameter("drop", 0.0)


func _goggles(at: Vector2) -> void:
	part(BOX, Stuff.RUBBER, at, Vector2(26.0, 12.0), Color("2e2842"), 10.0)
	for eye: float in [-1.0, 1.0]:
		var spot: Vector2 = at + Vector2(eye * 78.0, -14.0 * eye)
		part(DISC, Stuff.RUBBER, spot, Vector2(68.0, 68.0), Color("342d4a"), 16.0)
		hollow(spot, Vector2(52.0, 52.0), Color("a5560f"), 40.0, DISC)
		_glass(DISC, spot, Vector2(53.0, 53.0), Color("ffc27a"), 48.0)
