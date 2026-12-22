class_name LabProps
extends Control
## The instruments that lie on the bench around the dish, drawn once per dish and size:
## glassware, tools and the machine that belongs to the dish. All of it stays darker than
## the dish and leaves the corners with the readouts quiet.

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


func _draw() -> void:
	_glass = Palette.glass(dish)
	_life = Palette.mycelium(dish)
	match dish:
		DishDefs.DISH_UV:
			_lamp_bars()
		DishDefs.DISH_COLD:
			_cooling_pipe()
		DishDefs.DISH_REACTOR:
			_hoses()
		DishDefs.DISH_BLOOD:
			_syringes()
		DishDefs.DISH_LAB:
			_power_box()
	_other_dishes()
	# The larger readouts of a phone reach further down.
	_tube_rack(Vector2(size.x - 330.0, size.y * (0.66 if Mobile.is_phone() else 0.52)))
	if bare:
		return
	_pipette(Vector2(60.0, size.y * 0.62), Vector2(370.0, size.y * 0.5))
	_tweezers(Vector2(250.0, size.y * 0.67))


## Three more dishes stand in the half dark, each with something small in it.
func _other_dishes() -> void:
	_small_dish(Vector2(-20.0, size.y + 10.0), 250.0, 3)
	_small_dish(Vector2(size.x + 30.0, size.y - 20.0), 230.0, 8)
	_small_dish(Vector2(size.x * 0.5 - dish_radius - 250.0, -90.0), 170.0, 5)


func _small_dish(at: Vector2, radius: float, seed_value: int) -> void:
	draw_circle(at + DROP * 1.4, radius * 1.02, SHADOW, true, -1.0, true)
	draw_circle(at, radius, Palette.agar(dish).darkened(0.25), true, -1.0, true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for spot: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
		var from: Vector2 = at + out * radius * rng.randf_range(0.1, 0.65)
		var colony: float = radius * rng.randf_range(0.05, 0.16)
		draw_circle(from, colony * 1.5, Color(_life, 0.05), true, -1.0, true)
		draw_circle(from, colony, _life.darkened(0.68), true, -1.0, true)
		draw_circle(from, colony * 0.55, _life.darkened(0.55), true, -1.0, true)
	draw_arc(at, radius * 0.95, 0.0, TAU, 80, Color(_glass, 0.1), 3.0, true)
	draw_arc(at, radius, 0.0, TAU, 80, _glass.darkened(0.72), 9.0, true)
	draw_arc(at, radius + 2.0, PI * 1.05, PI * 1.6, 40, Color(_glass, 0.42), 3.0, true)
	draw_arc(at, radius * 0.9, PI * 1.15, PI * 1.45, 24, Color(_glass, 0.1), 10.0, true)


func _tube_rack(at: Vector2) -> void:
	var box: Rect2 = Rect2(at, Vector2(270.0, 118.0))
	_plate(box, Color("141d20"), 12.0)
	for tube: int in 4:
		var middle: Vector2 = at + Vector2(38.0 + 65.0 * float(tube), 59.0)
		draw_circle(middle, 27.0, Color(0.0, 0.0, 0.0, 0.6), true, -1.0, true)
		var fill: Color = [_life, Palette.nutrient(), _glass, _life][tube]
		draw_circle(middle, 22.0, fill.darkened(0.72), true, -1.0, true)
		draw_circle(middle + Vector2(3.0, 4.0), 13.0, fill.darkened(0.5), true, -1.0, true)
		draw_arc(middle, 22.0, 0.0, TAU, 32, _glass.darkened(0.5), 3.0, true)
		draw_arc(middle, 22.0, PI * 1.05, PI * 1.6, 12, Color(_glass, 0.75), 3.0, true)


func _pipette(from: Vector2, to: Vector2) -> void:
	var along: Vector2 = (to - from).normalized()
	var neck: Vector2 = to - along * 90.0
	draw_line(from + DROP, to + DROP, SHADOW, 20.0, true)
	draw_line(neck, to, _glass.darkened(0.45), 6.0, true)
	draw_line(from, neck, _glass.darkened(0.75), 24.0, true)
	draw_line(from + along * 70.0, neck, _life.darkened(0.6), 14.0, true)
	var side: Vector2 = along.orthogonal() * 6.0
	draw_line(from - side, neck - side, Color(_glass, 0.4), 3.0, true)
	draw_circle(from, 25.0, Color("1d2a2d"), true, -1.0, true)
	draw_circle(from, 17.0, Color("2b3d41"), true, -1.0, true)


func _tweezers(at: Vector2) -> void:
	for arm: float in [-1.0, 1.0]:
		var tip: Vector2 = at + Vector2(118.0, 34.0)
		var bend: Vector2 = at + Vector2(58.0, 17.0 + 13.0 * arm)
		var line: PackedVector2Array = PackedVector2Array([at, bend, tip])
		draw_polyline(_moved(line, DROP * 0.6), SHADOW, 9.0, true)
		draw_polyline(line, STEEL.darkened(0.5), 9.0, true)
		draw_polyline(_moved(line, Vector2(0.0, -2.0)), STEEL.darkened(0.1), 2.0, true)


## UV chamber: two lamp housings lean in from the sides.
func _lamp_bars() -> void:
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = dish_at + Vector2(side * (dish_radius + 74.0), 190.0)
		var box: Rect2 = Rect2(at - Vector2(34.0, 230.0), Vector2(68.0, 460.0))
		for halo: int in 4:
			var spread: float = 26.0 * float(halo + 1)
			draw_rect(box.grow(spread), Color(Palette.LAMP, 0.035))
		_plate(box, Color("1a1530"), 20.0)
		draw_line(
			at - Vector2(0.0, 196.0), at + Vector2(0.0, 196.0), Palette.LAMP.darkened(0.2), 20.0
		)
		draw_line(
			at - Vector2(0.0, 196.0),
			at + Vector2(0.0, 196.0),
			Palette.LAMP.lightened(0.55),
			7.0,
			true
		)
		_screw(box.position + Vector2(34.0, 16.0))
		_screw(box.end - Vector2(34.0, 16.0))


## Cold room: a frosted copper pipe winds round the dish and out of the picture.
func _cooling_pipe() -> void:
	for turn: int in 3:
		var radius: float = dish_radius + 74.0 + 40.0 * float(turn)
		var from: float = PI * 0.62
		var to: float = PI * 1.38
		for half: float in [0.0, PI]:
			var middle: Vector2 = dish_at + DROP * 0.7
			draw_arc(middle, radius, from + half, to + half, 90, SHADOW, 24.0, true)
			var copper: Color = Color("6b3a22")
			draw_arc(dish_at, radius, from + half, to + half, 90, copper.darkened(0.55), 22.0, true)
			draw_arc(dish_at, radius - 3.0, from + half, to + half, 90, copper, 10.0, true)
			var frost: Color = Color(Palette.ICE, 0.4)
			draw_arc(dish_at, radius - 7.0, from + half, to + half, 90, frost, 3.0, true)
			for bead: int in 26:
				var angle: float = lerpf(from, to, float(bead) / 25.0) + half
				var out: Vector2 = Vector2.RIGHT.rotated(angle)
				var fluff: float = 4.0 + 5.0 * absf(sin(float(bead) * 7.3 + float(turn)))
				draw_circle(dish_at + out * (radius + 6.0), fluff, Color(Palette.ICE, 0.22))


## Bioreactor: hoses and a pump with its wheel.
func _hoses() -> void:
	var pump: Vector2 = Vector2(size.x * 0.5 + dish_radius + 190.0, size.y * 0.72)
	_hose(
		[
			pump,
			pump + Vector2(-90.0, 160.0),
			dish_at + Vector2(dish_radius * 0.72, dish_radius * 0.8)
		],
		Color("24524c")
	)
	_hose(
		[
			Vector2(-20.0, size.y * 0.36),
			Vector2(220.0, size.y * 0.46),
			dish_at + Vector2(-dish_radius * 0.98, -dish_radius * 0.22)
		],
		Color("5a4a20")
	)
	_hose([pump, Vector2(size.x + 30.0, size.y * 0.62)], Color("24524c"))
	draw_circle(pump + DROP, 92.0, SHADOW, true, -1.0, true)
	draw_circle(pump, 88.0, Color("162426"), true, -1.0, true)
	draw_arc(pump, 88.0, 0.0, TAU, 64, STEEL.darkened(0.55), 7.0, true)
	for blade: int in 6:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(blade) / 6.0 + 0.2)
		draw_line(pump + out * 20.0, pump + out * 66.0, STEEL.darkened(0.4), 13.0, true)
	draw_circle(pump, 22.0, STEEL.darkened(0.3), true, -1.0, true)
	draw_arc(pump, 88.0, PI * 1.05, PI * 1.6, 24, Color(_glass, 0.4), 4.0, true)


func _hose(points: PackedVector2Array, color: Color) -> void:
	var line: PackedVector2Array = _curve(points)
	draw_polyline(_moved(line, DROP), SHADOW, 34.0, true)
	draw_polyline(line, color.darkened(0.62), 32.0, true)
	draw_polyline(line, color.darkened(0.2), 18.0, true)
	draw_polyline(_moved(line, Vector2(-3.0, -7.0)), Color(_glass, 0.3), 3.0, true)


## Blood agar: a steel tray with three loaded syringes.
func _syringes() -> void:
	var left: float = size.x * 0.5 + dish_radius + 60.0
	var tray: Rect2 = Rect2(Vector2(left, size.y * 0.68), Vector2(300.0, 190.0))
	_plate(tray, Color("252a2e"), 16.0)
	for index: int in 3:
		var from: Vector2 = tray.position + Vector2(30.0, 42.0 + 54.0 * float(index))
		var to: Vector2 = from + Vector2(150.0, 0.0)
		draw_line(from + Vector2(4.0, 7.0), to + Vector2(4.0, 7.0), SHADOW, 26.0)
		draw_line(from, to, _glass.darkened(0.72), 26.0)
		draw_line(from + Vector2(46.0, 0.0), to, Palette.SICK.darkened(0.45), 16.0)
		draw_line(to, to + Vector2(84.0, 0.0), STEEL, 3.0, true)
		draw_line(from - Vector2(18.0, 0.0), from + Vector2(46.0, 0.0), STEEL.darkened(0.4), 8.0)
		draw_line(from - Vector2(18.0, 15.0), from + Vector2(-18.0, 15.0), STEEL.darkened(0.3), 6.0)
		draw_line(from - Vector2(0.0, 8.0), to - Vector2(0.0, 8.0), Color(1.0, 1.0, 1.0, 0.25), 3.0)


## The lab: a fuse box with three switches, one for each machine.
func _power_box() -> void:
	var left: float = size.x * 0.5 + dish_radius + 80.0
	var box: Rect2 = Rect2(Vector2(left, size.y * 0.68), Vector2(280.0, 170.0))
	_plate(box, Color("23262b"), 14.0)
	for line: int in 3:
		var color: Color = HazardLayer.machine_color(line)
		var at: Vector2 = box.position + Vector2(56.0 + 84.0 * float(line), 74.0)
		var slot: Rect2 = Rect2(at - Vector2(17.0, 38.0), Vector2(34.0, 76.0))
		draw_rect(slot, Color(0.0, 0.0, 0.0, 0.7))
		draw_rect(Rect2(at - Vector2(13.0, 34.0), Vector2(26.0, 34.0)), color.darkened(0.35))
		draw_circle(at + Vector2(0.0, 62.0), 9.0, color, true, -1.0, true)
		draw_circle(at + Vector2(0.0, 62.0), 20.0, Color(color, 0.12), true, -1.0, true)
	for corner: Vector2 in [Vector2(16, 16), Vector2(264, 16), Vector2(16, 154), Vector2(264, 154)]:
		_screw(box.position + corner)


func _plate(box: Rect2, color: Color, corner: float) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(corner))
	style.border_color = color.lightened(0.12)
	style.border_width_top = 3
	style.border_width_left = 2
	style.shadow_color = SHADOW
	style.shadow_size = 18
	style.shadow_offset = DROP
	draw_style_box(style, box)


func _screw(at: Vector2) -> void:
	draw_circle(at, 7.0, STEEL.darkened(0.55), true, -1.0, true)
	draw_line(at - Vector2(4.0, 3.0), at + Vector2(4.0, 3.0), Color(0.0, 0.0, 0.0, 0.7), 2.0, true)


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
