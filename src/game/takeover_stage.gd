class_name TakeoverStage
extends Control
## The celebration over an eaten dish. While the shader sets the vein tree on fire, fruiting
## bodies break out of the trunks one after another and let go of their spores, the spores
## fill the room, and at the end the lab stamp comes down. Follows view.takeover.

signal stamped
signal fruited(at: Vector2)

const MAX_FRUITS: int = 34
const MAX_SPORES: int = 260
## Share of the takeover at which the first fruit shows, the last one, and the stamp.
const FIRST_FRUIT: float = 0.3
const LAST_FRUIT: float = 0.74
const STAMP_AT: float = 0.8
const STAMP_SECONDS: float = 0.22

var view: DishView
var final: bool = false
## Off once the card of the ending lies over the dish.
var show_stamp: bool = true

var _fruit: PackedVector2Array = PackedVector2Array()
var _fruit_size: PackedFloat32Array = PackedFloat32Array()
var _fruit_age: PackedFloat32Array = PackedFloat32Array()
var _spore: PackedVector2Array = PackedVector2Array()
var _spore_speed: PackedVector2Array = PackedVector2Array()
var _spore_age: PackedFloat32Array = PackedFloat32Array()
var _stamp_age: float = -1.0
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _font: Font
var _glow: Texture2D


func _ready() -> void:
	name = "TakeoverStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeBuilder.display_font(800)
	_glow = DishOverlay.make_glow()
	_rng.seed = 7


## Picks where the fruits will stand: thick veins, well apart, nearest to the origin first.
func plan(sim: DishSim) -> void:
	var spots: PackedVector2Array = PackedVector2Array()
	for attempt: int in 900:
		var turn: float = _rng.randf_range(0.0, TAU)
		var reach: float = sqrt(_rng.randf()) * (DishGrid.RADIUS - 9.0)
		var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		spot += Vector2.RIGHT.rotated(turn) * reach
		var needed: int = 40 if attempt < 500 else 6
		if sim.grid.flow[DishGrid.index_of(spot.x, spot.y)] < needed:
			continue
		var free: bool = true
		for other: Vector2 in spots:
			free = free and other.distance_to(spot) > 15.0
		if free:
			spots.append(spot)
		if spots.size() >= MAX_FRUITS:
			break
	var sorted: Array = Array(spots)
	sorted.sort_custom(
		func(a: Vector2, b: Vector2) -> bool:
			return a.distance_to(sim.origin) < b.distance_to(sim.origin)
	)
	for spot: Vector2 in sorted:
		_fruit.append(spot)
		_fruit_size.append(_rng.randf_range(0.7, 1.35))
		_fruit_age.append(-1.0)


func has_stamped() -> bool:
	return _stamp_age >= 0.0


func _process(delta: float) -> void:
	if view == null:
		return
	_time += delta
	var share: float = view.takeover
	for index: int in _fruit.size():
		var due: float = lerpf(FIRST_FRUIT, LAST_FRUIT, float(index) / float(_fruit.size()))
		if _fruit_age[index] < 0.0:
			if share >= due:
				_fruit_age[index] = 0.0
				fruited.emit(_fruit[index])
			continue
		var before: float = _fruit_age[index]
		_fruit_age[index] = before + delta
		if before < 0.35 and _fruit_age[index] >= 0.35:
			_release(index)
	for index: int in range(_spore.size() - 1, -1, -1):
		_spore_age[index] += delta
		_spore_speed[index] *= 1.0 - minf(delta * 0.9, 1.0)
		_spore_speed[index].y -= delta * 26.0
		_spore[index] += _spore_speed[index] * delta
		if _spore_age[index] > 3.2:
			_spore.remove_at(index)
			_spore_speed.remove_at(index)
			_spore_age.remove_at(index)
	if _stamp_age >= 0.0:
		_stamp_age += delta
	elif share >= STAMP_AT:
		_stamp_age = 0.0
		stamped.emit()
	queue_redraw()


func _release(index: int) -> void:
	var count: int = 3 if Juice.reduced_motion or Juice.simple_effects else 9
	var at: Vector2 = view.grid_to_local(_fruit[index])
	for spore: int in count:
		if _spore.size() >= MAX_SPORES:
			return
		var turn: float = _rng.randf_range(0.0, TAU)
		_spore.append(at)
		_spore_speed.append(Vector2.RIGHT.rotated(turn) * _rng.randf_range(60.0, 330.0))
		_spore_age.append(_rng.randf_range(0.0, 0.8))


func _draw() -> void:
	if view == null or view.sim == null:
		return
	var cell: float = view.cell_size()
	var dish: int = view.sim.spec.dish
	for index: int in _fruit.size():
		if _fruit_age[index] >= 0.0:
			_draw_fruit(index, cell, dish)
	for index: int in _spore.size():
		var share: float = _spore_age[index] / 3.2
		var alpha: float = smoothstep(1.0, 0.6, share)
		var radius: float = cell * (1.6 + 1.6 * share)
		var rect: Rect2 = Rect2(_spore[index] - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		draw_texture_rect(_glow, rect, false, Color(Palette.mycelium_hot(dish), alpha))
	if _stamp_age >= 0.0 and show_stamp:
		_draw_stamp(cell, dish)


## A little toadstool, seen from the front and a bit from above: shadow, stem with a ring,
## gills in the dark under the cap, the cap with its light and its warts.
func _draw_fruit(index: int, cell: float, dish: int) -> void:
	var age: float = _fruit_age[index]
	var grow: float = 1.0
	if not Juice.reduced_motion:
		var t: float = clampf(age / 0.45, 0.0, 1.0)
		grow = 1.0 + 2.4 * pow(t - 1.0, 3.0) + 1.4 * pow(t - 1.0, 2.0)
	if grow <= 0.01:
		return
	var at: Vector2 = view.grid_to_local(_fruit[index])
	var unit: float = cell * 6.0 * _fruit_size[index] * grow
	var life: Color = Palette.mycelium(dish)
	var hot: Color = Palette.mycelium_hot(dish)
	var lean: float = sin(float(index) * 2.7) * 0.22
	_oval(at + Vector2(unit * 0.3, unit * 0.1), unit * 0.85, 0.42, Color(0, 0, 0, 0.4))
	draw_set_transform(at, lean, Vector2.ONE)
	var stem: PackedVector2Array = PackedVector2Array(
		[
			Vector2(-unit * 0.27, unit * 0.06),
			Vector2(-unit * 0.15, -unit * 0.85),
			Vector2(unit * 0.15, -unit * 0.85),
			Vector2(unit * 0.27, unit * 0.06)
		]
	)
	draw_colored_polygon(stem, hot.darkened(0.3))
	draw_line(
		Vector2(-unit * 0.12, 0.0), Vector2(-unit * 0.06, -unit * 0.8), hot, unit * 0.12, true
	)
	var top: Vector2 = at + Vector2(0.0, -unit * 0.95).rotated(lean)
	_oval(top, unit * 0.96, 0.4, life.darkened(0.78), lean)
	_dome(top, unit, lean, life.darkened(0.45))
	_dome(top - Vector2(unit * 0.05, unit * 0.05), unit * 0.9, lean, life.darkened(0.08))
	_dome(top - Vector2(unit * 0.12, unit * 0.2), unit * 0.6, lean, life.lightened(0.22))
	for wart: int in 5:
		var out: Vector2 = [
			Vector2(-0.55, -0.22),
			Vector2(-0.12, -0.52),
			Vector2(0.32, -0.38),
			Vector2(0.62, -0.12),
			Vector2(0.06, -0.14)
		][wart]
		_oval(top + (out * unit).rotated(lean), unit * 0.12, 0.7, hot, lean)
	var pop: float = clampf(1.0 - (age - 0.3) * 2.2, 0.0, 1.0) if age > 0.3 else 0.0
	if pop > 0.0:
		var ring: float = unit * lerpf(2.6, 0.9, pop)
		draw_arc(top, ring, 0.0, TAU, 32, Color(hot, pop * 0.7), cell * 0.7 * pop, true)


func _oval(at: Vector2, radius: float, flat: float, color: Color, turn: float = 0.0) -> void:
	draw_set_transform(at, turn, Vector2(1.0, flat))
	draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The upper half of the cap, closed below by a flat curve.
func _dome(at: Vector2, radius: float, turn: float, color: Color) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	for step: int in 17:
		var angle: float = PI + PI * float(step) / 16.0
		line.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.78))
	for step: int in range(1, 8):
		var angle: float = PI * float(step) / 8.0
		line.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.24))
	draw_set_transform(at, turn, Vector2.ONE)
	draw_colored_polygon(line, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A rubber stamp on the lower edge of the dish: name of the dish and the verdict.
func _draw_stamp(cell: float, dish: int) -> void:
	var t: float = clampf(_stamp_age / STAMP_SECONDS, 0.0, 1.0)
	var drop: float = 1.0 if Juice.reduced_motion else lerpf(2.1, 1.0, t * t)
	var middle: Vector2 = view.grid_to_local(Vector2(DishGrid.CENTER, DishGrid.CENTER))
	var at: Vector2 = middle + Vector2(0.0, cell * 54.0)
	var word: String = tr("TAKEOVER_FINAL" if final else "TAKEOVER_STAMP").to_upper()
	var title: String = tr(DishDefs.name_key(dish))
	var font_size: int = int(cell * 13.0)
	var small: int = maxi(int(cell * 4.6), 18)
	var extent: Vector2 = _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var wide: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var half: Vector2 = Vector2(maxf(extent.x, wide) * 0.5 + cell * 6.0, cell * 13.0)
	var ink: Color = Palette.mycelium_hot(dish)
	draw_set_transform(at, deg_to_rad(-5.0), Vector2.ONE * drop)
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = Color(Palette.BACKGROUND_DEEP, 0.82 * t)
	plate.border_color = Color(ink, t)
	plate.set_border_width_all(maxi(int(cell * 0.9), 3))
	plate.set_corner_radius_all(int(cell * 2.4))
	plate.shadow_color = Color(0.0, 0.0, 0.0, 0.5 * t)
	plate.shadow_size = int(cell * 4.0)
	draw_style_box(plate, Rect2(-half, half * 2.0))
	var inner: Rect2 = Rect2(-half, half * 2.0).grow(-cell * 1.9)
	draw_rect(inner, Color(ink, 0.45 * t), false, 2.0)
	var line: Vector2 = Vector2(-wide * 0.5, -cell * 5.2)
	draw_string(_font, line, title, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(ink, 0.8 * t))
	var base: Vector2 = Vector2(-extent.x * 0.5, cell * 7.4)
	var life: Color = Palette.mycelium(dish)
	draw_string(_font, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(life, t))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
