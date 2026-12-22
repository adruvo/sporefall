class_name LabProps
extends Control
## The things that lie on the bench of a dish and never move, painted once per dish and
## size: the notebook by the window, goggles in the lamp room, the frosted pipe of the cold
## room, hoses, a tray of steel and what is left of the last lab. Instruments that work are
## in LabMachines. Everything stays darker than the dish.

const STEEL: Color = Color("7d9197")
const SHADOW: Color = Color(0.0, 0.0, 0.0, 0.42)
const DROP: Vector2 = Vector2(10.0, 18.0)

var dish: int = 0
var dish_at: Vector2 = Vector2(960.0, 540.0)
var dish_radius: float = 480.0
## The menu keeps its left side free for the buttons.
var bare: bool = false

var _glass: Color
var _life: Color


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(new_dish: int, at: Vector2, radius: float) -> void:
	dish = new_dish
	dish_at = at
	dish_radius = radius
	queue_redraw()


## Middle of the free room beside the dish: left (-1) below the biomass, right (1) below the
## dials. The larger readouts of a phone reach further down.
static func spot(side: int, room: Vector2, at: Vector2, radius: float) -> Vector2:
	var phone: bool = Mobile.is_phone()
	if side < 0:
		return Vector2((at.x - radius) * 0.5, room.y * (0.72 if phone else 0.577))
	return Vector2((at.x + radius + room.x) * 0.5, room.y * (0.725 if phone else 0.67))


func _draw() -> void:
	_glass = Palette.glass(dish)
	_life = Palette.mycelium(dish)
	match dish:
		DishDefs.DISH_AGAR:
			_school_bench()
		DishDefs.DISH_UV:
			_lamp_room()
		DishDefs.DISH_COLD:
			_cold_room()
		DishDefs.DISH_REACTOR:
			_reactor_floor()
		DishDefs.DISH_BLOOD:
			_theatre()
		DishDefs.DISH_LAB:
			_lost_lab()


func _school_bench() -> void:
	_stack_of_dishes(Vector2(size.x - 40.0, size.y + 10.0), 190.0)
	_small_dish(Vector2(size.x * 0.5 - dish_radius - 190.0, -80.0), 170.0, 5)
	if bare:
		return
	_notebook(Vector2(-30.0, size.y - 190.0), -0.16)
	_pencil(Vector2(330.0, size.y - 60.0), Vector2(150.0, size.y - 20.0))


## A page with the drawing of a colony, as somebody saw it on the first day.
func _notebook(at: Vector2, angle: float) -> void:
	draw_set_transform(at, angle)
	var page: Rect2 = Rect2(0.0, 0.0, 330.0, 300.0)
	draw_rect(Rect2(page.position + DROP, page.size), SHADOW)
	draw_rect(page.grow(7.0), Color("3a2416"))
	draw_rect(page, Color("8a7f68"))
	for line: int in 9:
		var y: float = 34.0 + 30.0 * float(line)
		draw_line(Vector2(12.0, y), Vector2(318.0, y), Color(0.2, 0.3, 0.4, 0.25), 1.5)
	var ink: Color = Color(0.13, 0.17, 0.2, 0.75)
	var middle: Vector2 = Vector2(214.0, 118.0)
	draw_arc(middle, 76.0, 0.0, TAU, 60, ink, 2.5, true)
	for arm: int in 9:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 9.0 + 0.3)
		var bend: Vector2 = middle + out * 32.0 + out.orthogonal() * (7.0 if arm % 2 == 0 else -7.0)
		draw_polyline(
			PackedVector2Array([middle, bend, middle + out * (50.0 + 7.0 * float(arm % 3))]),
			ink,
			2.0,
			true
		)
	for word: int in 5:
		var y: float = 60.0 + 30.0 * float(word)
		var wave: PackedVector2Array = PackedVector2Array()
		for step: int in 18:
			wave.append(
				Vector2(22.0 + 5.5 * float(step), y + 4.0 * sin(float(step * (word + 2)) * 1.7))
			)
		draw_polyline(wave, ink, 1.8, true)
	draw_set_transform(Vector2.ZERO)


func _pencil(from: Vector2, to: Vector2) -> void:
	var along: Vector2 = (to - from).normalized()
	draw_line(from + DROP * 0.5, to + DROP * 0.5, SHADOW, 13.0, true)
	draw_line(from, to, Color("9a6a1c"), 13.0, true)
	draw_line(from - along.orthogonal() * 3.0, to - along.orthogonal() * 3.0, Color("d09a3a"), 3.0)
	draw_line(from, from - along * 24.0, Color("b89468"), 8.0, true)
	draw_line(from - along * 18.0, from - along * 30.0, Color("20242a"), 4.0, true)


func _stack_of_dishes(at: Vector2, radius: float) -> void:
	for level: int in 3:
		var lift: Vector2 = Vector2(-9.0, -13.0) * float(level)
		_small_dish(at + lift, radius, 8 + level)


func _small_dish(at: Vector2, radius: float, seed_value: int) -> void:
	draw_circle(at + DROP * 1.4, radius * 1.02, SHADOW, true, -1.0, true)
	draw_circle(at, radius, Palette.agar(dish).darkened(0.25), true, -1.0, true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for colony_index: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
		var from: Vector2 = at + out * radius * rng.randf_range(0.1, 0.65)
		var colony: float = radius * rng.randf_range(0.05, 0.16)
		draw_circle(from, colony, _life.darkened(0.62), true, -1.0, true)
		draw_circle(from, colony * 0.55, _life.darkened(0.5), true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 80, _glass.darkened(0.66), 9.0, true)
	draw_arc(at, radius + 2.0, PI * 1.05, PI * 1.6, 40, Color(_glass, 0.5), 3.0, true)
	draw_arc(at, radius * 0.9, PI * 1.15, PI * 1.45, 24, Color(_glass, 0.12), 10.0, true)


## Goggles hang over the corner, and a coil of black cable feeds the tubes.
func _lamp_room() -> void:
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = dish_at + Vector2(side * (dish_radius + 74.0), 0.0)
		_hose(
			[
				at + Vector2(0.0, 420.0),
				at + Vector2(side * 70.0, 520.0),
				Vector2(at.x, size.y + 60.0)
			],
			Color("2a2440")
		)
	if bare:
		return
	var goggles: Vector2 = Vector2(150.0, size.y - 60.0)
	for eye: float in [-1.0, 1.0]:
		var at: Vector2 = goggles + Vector2(eye * 78.0, -14.0 * eye)
		draw_circle(at + DROP, 66.0, SHADOW, true, -1.0, true)
		draw_circle(at, 66.0, Color("15121f"), true, -1.0, true)
		draw_circle(at, 51.0, Color("5a2a08"), true, -1.0, true)
		draw_circle(at + Vector2(8.0, 9.0), 38.0, Color("a5560f"), true, -1.0, true)
		draw_arc(at, 44.0, PI * 1.05, PI * 1.5, 18, Color(1.0, 0.85, 0.6, 0.75), 5.0, true)
	draw_line(goggles - Vector2(14.0, -4.0), goggles + Vector2(14.0, -4.0), Color("15121f"), 20.0)


## A frosted copper pipe winds round the dish and out of the picture.
func _cold_room() -> void:
	for lap: int in 2:
		var radius: float = dish_radius + 62.0 + 44.0 * float(lap)
		var from: float = PI * 0.66
		var to: float = PI * 1.34
		for half: float in [0.0, PI]:
			draw_arc(dish_at + DROP * 0.7, radius, from + half, to + half, 90, SHADOW, 26.0, true)
			var copper: Color = Color("8a4a2a")
			draw_arc(dish_at, radius, from + half, to + half, 90, copper.darkened(0.6), 25.0, true)
			draw_arc(dish_at, radius - 3.0, from + half, to + half, 90, copper, 12.0, true)
			draw_arc(
				dish_at,
				radius - 8.0,
				from + half,
				to + half,
				90,
				Color(Palette.ICE, 0.55),
				4.0,
				true
			)
			for bead: int in 34:
				var angle: float = lerpf(from, to, float(bead) / 33.0) + half
				var out: Vector2 = Vector2.RIGHT.rotated(angle)
				var fluff: float = 5.0 + 8.0 * absf(sin(float(bead) * 7.3 + float(lap)))
				var tint: Color = Color(Palette.ICE, 0.26)
				draw_circle(dish_at + out * (radius + 7.0), fluff, tint, true, -1.0, true)


## Hoses to the pump and to the feed, bolted to a warm floor.
func _reactor_floor() -> void:
	var pump: Vector2 = spot(1, size, dish_at, dish_radius)
	_hose(
		[
			pump,
			pump + Vector2(-110.0, 200.0),
			dish_at + Vector2(dish_radius * 0.72, dish_radius * 0.8)
		],
		Color("8a5a1e")
	)
	_hose(
		[pump, pump + Vector2(120.0, -90.0), Vector2(size.x + 40.0, pump.y - 60.0)], Color("8a5a1e")
	)
	var flask: Vector2 = spot(-1, size, dish_at, dish_radius)
	if not bare:
		_hose(
			[
				flask + Vector2(40.0, -60.0),
				flask + Vector2(150.0, -150.0),
				dish_at + Vector2(-dish_radius * 0.98, -dish_radius * 0.12)
			],
			Color("a8341e")
		)
	for bolt: Vector2 in [
		Vector2(30.0, size.y - 30.0),
		Vector2(size.x - 30.0, size.y - 30.0),
		Vector2(size.x - 30.0, 30.0)
	]:
		draw_circle(bolt + Vector2(3.0, 6.0), 19.0, SHADOW, true, -1.0, true)
		draw_circle(bolt, 18.0, Color("5e4a32"), true, -1.0, true)
		draw_arc(bolt, 16.0, PI, PI * 1.6, 12, Color("c8a878"), 3.0, true)


func _hose(points: PackedVector2Array, color: Color) -> void:
	var line: PackedVector2Array = _curve(points)
	draw_polyline(_moved(line, DROP), SHADOW, 34.0, true)
	draw_polyline(line, color.darkened(0.62), 32.0, true)
	draw_polyline(line, color.darkened(0.2), 18.0, true)
	draw_polyline(_moved(line, Vector2(-3.0, -7.0)), Color(1.0, 0.95, 0.85, 0.3), 3.0, true)


## Steel on red cloth: scalpels, forceps and a bowl.
func _theatre() -> void:
	var bowl: Vector2 = Vector2(size.x - 20.0, size.y + 10.0)
	draw_circle(bowl + DROP * 1.5, 150.0, SHADOW, true, -1.0, true)
	draw_circle(bowl, 150.0, STEEL.darkened(0.45), true, -1.0, true)
	draw_circle(bowl, 132.0, STEEL.darkened(0.7), true, -1.0, true)
	draw_circle(bowl + Vector2(6.0, 8.0), 104.0, Color("4e0711"), true, -1.0, true)
	draw_arc(bowl, 141.0, PI, PI * 1.5, 40, STEEL.lightened(0.35), 5.0, true)
	if bare:
		return
	for blade: int in 3:
		var from: Vector2 = Vector2(300.0 + 52.0 * float(blade), size.y + 40.0)
		var to: Vector2 = from + Vector2(26.0, -190.0 - 16.0 * float(blade))
		var along: Vector2 = (to - from).normalized()
		draw_line(from + DROP, to + DROP, SHADOW, 12.0, true)
		draw_line(from, to, STEEL.darkened(0.35), 13.0, true)
		draw_line(from - Vector2(3.0, 0.0), to - Vector2(3.0, 0.0), STEEL.lightened(0.3), 3.0, true)
		var side: Vector2 = along.orthogonal() * 8.0
		draw_colored_polygon(
			PackedVector2Array([to + side, to - side, to + along * 52.0 + side * 0.4]),
			STEEL.lightened(0.15)
		)


## Papers, a fallen tube and threads of growth over all of it.
func _lost_lab() -> void:
	_small_dish(Vector2(size.x + 20.0, size.y + 20.0), 180.0, 8)
	if not bare:
		for sheet: int in 3:
			draw_set_transform(
				Vector2(-20.0 + 60.0 * float(sheet), size.y - 130.0 + 26.0 * float(sheet)),
				-0.3 + 0.24 * float(sheet)
			)
			draw_rect(Rect2(DROP * 0.6, Vector2(190.0, 240.0)), SHADOW)
			draw_rect(Rect2(0.0, 0.0, 190.0, 240.0), Color("6e6a58").darkened(0.12 * float(sheet)))
			for line: int in 6:
				var y: float = 24.0 + 20.0 * float(line)
				draw_line(Vector2(16.0, y), Vector2(160.0, y), Color(0.1, 0.1, 0.1, 0.5), 3.0)
		draw_set_transform(Vector2.ZERO)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	for vine: int in 14:
		var left: bool = vine % 2 == 0
		var from: Vector2 = Vector2(0.0 if left else size.x, rng.randf_range(0.25, 1.0) * size.y)
		_vine(
			from,
			(0.0 if left else PI) + rng.randf_range(-0.5, 0.5),
			rng.randf_range(9.0, 17.0),
			rng
		)


## A thread that wanders over the bench, with small caps where it rests.
func _vine(from: Vector2, dir: float, steps: float, rng: RandomNumberGenerator) -> void:
	var line: PackedVector2Array = PackedVector2Array([from])
	for step: int in int(steps):
		dir += rng.randf_range(-0.42, 0.42)
		var next: Vector2 = line[line.size() - 1] + Vector2.RIGHT.rotated(dir) * 26.0
		if next.distance_to(dish_at) < dish_radius + 26.0:
			break
		line.append(next)
	if line.size() < 3:
		return
	draw_polyline(_moved(line, Vector2(4.0, 7.0)), SHADOW, 10.0, true)
	draw_polyline(line, _life.darkened(0.7), 10.0, true)
	draw_polyline(line, _life.darkened(0.4), 5.0, true)
	draw_polyline(_moved(line, Vector2(-1.0, -2.0)), Color(_life.lightened(0.3), 0.5), 1.8, true)
	for index: int in range(2, line.size(), 3):
		var cap: Vector2 = line[index]
		var reach: float = rng.randf_range(6.0, 15.0)
		draw_circle(cap + Vector2(3.0, 5.0), reach, SHADOW, true, -1.0, true)
		draw_circle(cap, reach, _life.darkened(0.5), true, -1.0, true)
		draw_circle(cap - Vector2(1.0, 2.0) * reach * 0.2, reach * 0.55, _life.darkened(0.22), true)


func _moved(line: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var result: PackedVector2Array = line.duplicate()
	for index: int in result.size():
		result[index] += by
	return result


## A soft line through a few points.
func _curve(points: PackedVector2Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	for index: int in points.size():
		var before: Vector2 = points[maxi(index - 1, 0)]
		var after: Vector2 = points[mini(index + 1, points.size() - 1)]
		var lean: Vector2 = (after - before) * 0.22
		curve.add_point(points[index], -lean, lean)
	return curve.tessellate(4, 3.0)
