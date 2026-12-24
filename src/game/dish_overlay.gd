class_name DishOverlay
extends Control
## Everything drawn on top of the dish shader: nutrient nodes, rival cores, tip sparks,
## spores in flight, the pointer and short lived effects. A ring always means danger. What
## goes well glows and sparks, and numbers stay few and small.

enum Pointer { HIDDEN, IDLE, DROP, DROP_BLOCKED, STEER, CUT, BURST }

const MAX_SPARKS: int = 420
const TEXT_SECONDS: float = 1.1
## Sparks and rings move this often, on a screen of 144 Hz too. With simple graphics they
## keep to the ticks of the run.
const FRAME_SECONDS: float = 1.0 / 62.0
const GAIN_REACH: float = 44.0
## Radius in cells up to which a light has its full strength.
const FULL_GLOW: float = 12.0
## Numbers at the same time. The next gain counts up the nearest one instead.
const MOST_GAINS: int = 2
const GAIN_SIZE: int = 30
const GAIN_SECONDS: float = 0.7
## Room that one floating word takes, in grid cells.
const TEXT_ROOM: Vector2 = Vector2(20.0, 8.0)
const TRAIL_SECONDS: float = 0.35
const BEAD_SECONDS: float = 0.55

var view: DishView
var pointer: Pointer = Pointer.HIDDEN
var pointer_grid: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
## 0 to 1, drawn as an arc around the pointer.
var pointer_energy: float = 1.0
var show_ring: bool = true
var show_tips: bool = true
## Best coverage on this dish before the run: marks below it are done.
var best: float = 0.0
## Where the hint of the moment works: a spot (ZERO without one) or a stroke of two points.
var marker: Vector2 = Vector2.ZERO
var marker_cut: PackedVector2Array = PackedVector2Array()

var _marker_radius: float = 0.0
var _wait: float = 0.0
var _time: float = 0.0
var _glow: GradientTexture2D
var _comb: ImageTexture
var _font: Font
var _ring_at: PackedVector2Array = PackedVector2Array()
var _ring_age: PackedFloat32Array = PackedFloat32Array()
var _ring_life: PackedFloat32Array = PackedFloat32Array()
var _ring_size: PackedFloat32Array = PackedFloat32Array()
var _ring_color: PackedColorArray = PackedColorArray()
## 1 for a soft light instead of a ring.
var _ring_soft: PackedByteArray = PackedByteArray()
var _spark_at: PackedVector2Array = PackedVector2Array()
var _spark_speed: PackedVector2Array = PackedVector2Array()
var _spark_age: PackedFloat32Array = PackedFloat32Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_color: PackedColorArray = PackedColorArray()
var _text: PackedStringArray = PackedStringArray()
var _text_at: PackedVector2Array = PackedVector2Array()
var _text_age: PackedFloat32Array = PackedFloat32Array()
var _text_size: PackedInt32Array = PackedInt32Array()
var _text_color: PackedColorArray = PackedColorArray()
## Biomass in the number, 0 for words.
var _text_gain: PackedInt32Array = PackedInt32Array()
var _trail: PackedVector2Array = PackedVector2Array()
var _trail_age: PackedFloat32Array = PackedFloat32Array()
var _zap_from: PackedVector2Array = PackedVector2Array()
var _zap_to: PackedVector2Array = PackedVector2Array()
var _zap_age: PackedFloat32Array = PackedFloat32Array()
var _bead_from: PackedVector2Array = PackedVector2Array()
var _bead_to: PackedVector2Array = PackedVector2Array()
var _bead_age: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeBuilder.display_font(700)
	_glow = make_glow()
	_comb = SoftBrush.comb()


## A soft round light, the base of everything that glows.
static func make_glow() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.35, Color(1.0, 1.0, 1.0, 0.35))
	var glow: GradientTexture2D = GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 64
	glow.height = 64
	return glow


func reset() -> void:
	_ring_at.clear()
	_ring_age.clear()
	_ring_life.clear()
	_ring_size.clear()
	_ring_color.clear()
	_ring_soft.clear()
	_spark_at.clear()
	_spark_speed.clear()
	_spark_age.clear()
	_spark_life.clear()
	_spark_color.clear()
	_text.clear()
	_text_at.clear()
	_text_age.clear()
	_text_size.clear()
	_text_color.clear()
	_text_gain.clear()
	_trail.clear()
	_trail_age.clear()
	_zap_from.clear()
	_zap_to.clear()
	_zap_age.clear()
	_bead_from.clear()
	_bead_to.clear()
	_bead_age.clear()


## Expanding ring at a grid position. size is the final radius in cells.
func add_ring(grid_point: Vector2, size_cells: float, color: Color, seconds: float = 0.5) -> void:
	_ring_at.append(grid_point)
	_ring_age.append(0.0)
	_ring_life.append(seconds)
	_ring_size.append(size_cells)
	_ring_color.append(color)
	_ring_soft.append(0)


## Light that runs outward through the mat: how the colony feels a blow.
func ripple(grid_point: Vector2, power: float) -> void:
	if view != null:
		view.ripple(grid_point, power)


## A soft light that fades: something good happened here. The larger it is the fainter, or it
## would hide the colony it is meant to praise.
func add_glow(grid_point: Vector2, size_cells: float, color: Color, seconds: float = 0.5) -> void:
	var faint: float = minf(FULL_GLOW / maxf(size_cells, 1.0), 1.0)
	add_ring(grid_point, size_cells, Color(color, color.a * faint), seconds)
	_ring_soft[_ring_soft.size() - 1] = 1


## Burst of sparks flying out of a grid position. speed in cells per second.
func add_sparks(grid_point: Vector2, count: int, color: Color, speed: float = 22.0) -> void:
	var wanted: int = count / 3 if Juice.reduced_motion or Juice.simple_effects else count * 3 / 5
	for index: int in wanted:
		if _spark_at.size() >= MAX_SPARKS:
			return
		var angle: float = _rng.randf_range(0.0, TAU)
		_spark_at.append(grid_point)
		_spark_speed.append(Vector2.RIGHT.rotated(angle) * speed * _rng.randf_range(0.25, 1.0))
		_spark_age.append(0.0)
		_spark_life.append(_rng.randf_range(0.35, 0.8))
		_spark_color.append(color)


## A word and a number at one spot stand above each other, not on top of each other.
func _free_spot(wanted: Vector2) -> Vector2:
	var spot: Vector2 = wanted
	for index: int in _text_at.size():
		var apart: Vector2 = (_text_at[index] - spot).abs()
		if _text_age[index] < GAIN_SECONDS and apart.x < TEXT_ROOM.x and apart.y < TEXT_ROOM.y:
			spot.y = _text_at[index].y - TEXT_ROOM.y
	return spot


## Number or word that floats up from a grid position.
func add_text(grid_point: Vector2, text: String, color: Color, font_size: int = 30) -> void:
	_text_at.append(_free_spot(grid_point))
	_text.append(text)
	_text_age.append(0.0)
	_text_size.append(font_size)
	_text_color.append(color)
	_text_gain.append(0)


## Biomass that was gained at a spot. Gains close together count up in one number, and there
## are never more than two: twenty bites in a second are not twenty numbers.
func add_gain(grid_point: Vector2, amount: int, font_size: int) -> void:
	var nearest: int = -1
	var apart: float = INF
	var alive: int = 0
	for index: int in _text.size():
		if _text_gain[index] <= 0 or _text_age[index] > GAIN_SECONDS:
			continue
		alive += 1
		var distance: float = _text_at[index].distance_to(grid_point)
		if distance < apart:
			apart = distance
			nearest = index
	if nearest >= 0 and (apart < GAIN_REACH or alive >= MOST_GAINS):
		_text_gain[nearest] += amount
		_text[nearest] = "+%d" % _text_gain[nearest]
		_text_size[nearest] = mini(maxi(_text_size[nearest], font_size), GAIN_SIZE)
		_text_age[nearest] = minf(_text_age[nearest], 0.2)
		return
	add_text(grid_point, "+%d" % amount, Palette.nutrient(), mini(font_size, GAIN_SIZE))
	_text_gain[_text_gain.size() - 1] = amount


## One more point of the blade trail while the player prunes.
func add_trail_point(grid_point: Vector2) -> void:
	_trail.append(grid_point)
	_trail_age.append(0.0)


func add_zap(from: Vector2, to: Vector2) -> void:
	_zap_from.append(from)
	_zap_to.append(to)
	_zap_age.append(0.0)


## A drop of sap that runs from a cut to the edge, where a new tip breaks out.
func add_bead(from: Vector2, to: Vector2) -> void:
	_bead_from.append(from)
	_bead_to.append(to)
	_bead_age.append(0.0)


func mark_spot(grid_point: Vector2, radius: float) -> void:
	marker = grid_point
	marker_cut.clear()
	_marker_radius = radius


func mark_cut(stroke: PackedVector2Array) -> void:
	marker = Vector2.ZERO
	marker_cut = stroke


func clear_marker() -> void:
	marker = Vector2.ZERO
	marker_cut.clear()


func has_spot() -> bool:
	return marker != Vector2.ZERO


func has_marker() -> bool:
	return has_spot() or marker_cut.size() == 2


func effect_count() -> int:
	return _ring_at.size() + _spark_at.size() + _text.size() + _zap_from.size() + _bead_from.size()


func _process(delta: float) -> void:
	_time += delta
	_age(_ring_age, delta)
	_age(_spark_age, delta)
	_age(_text_age, delta)
	_age(_trail_age, delta)
	_age(_zap_age, delta)
	_age(_bead_age, delta)
	for index: int in _spark_at.size():
		_spark_at[index] += _spark_speed[index] * delta
		_spark_speed[index] *= 1.0 - minf(delta * 2.5, 1.0)
	_drop_old()
	_wait += delta
	var due: bool = view == null or view.fresh
	if due or (not Juice.simple_effects and _wait >= FRAME_SECONDS):
		_wait = 0.0
		queue_redraw()


func _age(ages: PackedFloat32Array, delta: float) -> void:
	for index: int in ages.size():
		ages[index] += delta


func _drop_old() -> void:
	for index: int in range(_ring_at.size() - 1, -1, -1):
		if _ring_age[index] >= _ring_life[index]:
			_ring_at.remove_at(index)
			_ring_age.remove_at(index)
			_ring_life.remove_at(index)
			_ring_size.remove_at(index)
			_ring_color.remove_at(index)
			_ring_soft.remove_at(index)
	for index: int in range(_spark_at.size() - 1, -1, -1):
		if _spark_age[index] >= _spark_life[index]:
			_spark_at.remove_at(index)
			_spark_speed.remove_at(index)
			_spark_age.remove_at(index)
			_spark_life.remove_at(index)
			_spark_color.remove_at(index)
	for index: int in range(_text.size() - 1, -1, -1):
		if _text_age[index] >= TEXT_SECONDS:
			_text.remove_at(index)
			_text_at.remove_at(index)
			_text_age.remove_at(index)
			_text_size.remove_at(index)
			_text_color.remove_at(index)
			_text_gain.remove_at(index)
	while not _trail.is_empty() and _trail_age[0] >= TRAIL_SECONDS:
		_trail.remove_at(0)
		_trail_age.remove_at(0)
	for index: int in range(_zap_from.size() - 1, -1, -1):
		if _zap_age[index] >= 0.4:
			_zap_from.remove_at(index)
			_zap_to.remove_at(index)
			_zap_age.remove_at(index)
	for index: int in range(_bead_from.size() - 1, -1, -1):
		if _bead_age[index] >= BEAD_SECONDS:
			add_sparks(_bead_to[index], 5, Palette.ACCENT_BRIGHT, 14.0)
			_bead_from.remove_at(index)
			_bead_to.remove_at(index)
			_bead_age.remove_at(index)


func _draw() -> void:
	if view == null or view.sim == null:
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	_draw_nodes(sim, cell)
	if not sim.consumed:
		_draw_stores(sim, cell)
	_draw_cores(sim, cell)
	if show_tips:
		_draw_tips(sim, cell)
	_draw_spores(sim, cell)
	_draw_beads(cell)
	_draw_effects(cell)
	_draw_marker(cell)
	_draw_pointer(sim, cell)


func _glow_at(center: Vector2, radius: float, color: Color) -> void:
	var rect: Rect2 = Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	draw_texture_rect(_glow, rect, false, color)


## All the light first, then all the bodies: what shares a texture is one drawing.
func _draw_nodes(sim: DishSim, cell: float) -> void:
	var content: DishContent = sim.content
	var color: Color = Palette.nutrient()
	for body: bool in [false, true]:
		for node: int in content.node_count():
			if sim.node_alive[node] == 0 or content.node_bloom[node] != 0:
				continue
			var at: Vector2 = view.grid_to_local(content.node_position(node))
			var radius: float = content.node_radius[node] * cell * (1.0 - view.takeover)
			if radius < 1.0:
				continue
			var beat: float = 1.0
			if not Juice.reduced_motion:
				beat = 1.0 + 0.08 * sin(_time * 3.0 + float(node) * 1.3)
			if not body:
				_glow_at(at, radius * 3.2 * beat, Color(color, 0.42))
			elif content.node_value[node] >= DishLayout.CRYSTAL_VALUE:
				_draw_crystal(at, radius * beat, color)
			else:
				SoftBrush.disc(self, at, radius * 0.78 * beat, color)
				SoftBrush.disc(self, at, radius * 0.5 * beat, color.lightened(0.35))
			if body:
				var shine: Vector2 = at - Vector2(radius, radius) * 0.25
				SoftBrush.disc(self, shine, radius * 0.18, Color(1.0, 1.0, 1.0, 0.9))


func _draw_crystal(at: Vector2, radius: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 7:
		var angle: float = TAU * float(corner % 6) / 6.0 + _time * 0.3
		points.append(at + Vector2.from_angle(angle) * radius * (1.0 if corner % 2 == 0 else 0.62))
	draw_colored_polygon(points.slice(0, 6), color.lightened(0.25))
	draw_polyline(points, Color.WHITE, 2.0, true)


## What a hoarder saves: sealed cells of honey in the mat, waiting for a burst. Flat and dark,
## so they are never taken for food. On a full dish only those close to the pointer stay clear.
func _draw_stores(sim: DishSim, cell: float) -> void:
	var calm: float = 0.62 * view.settled()
	var half: Vector2 = Vector2(cell, cell) * 2.4
	for spot: Vector2 in sim.stores.spots:
		var far: float = smoothstep(14.0, 30.0, spot.distance_to(pointer_grid))
		var color: Color = Color(Palette.nutrient(), 1.0 - calm * far)
		draw_texture_rect(_comb, Rect2(view.grid_to_local(spot) - half, half * 2.0), false, color)


func _draw_cores(sim: DishSim, cell: float) -> void:
	var color: Color = Palette.rival()
	if sim.consumed and view.takeover > 0.3:
		return
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if not sim.threats.is_colony_alive(colony) or sim.threats.is_strain(colony):
			continue
		var at: Vector2 = view.grid_to_local(sim.threats.core_position(colony))
		var beat: float = 0.0 if Juice.reduced_motion else sin(_time * 2.0 + float(colony))
		_glow_at(at, cell * (7.0 + beat), Color(color, 0.5))
		SoftBrush.disc(self, at, cell * 2.1, Color(0.12, 0.0, 0.08, 0.9))
		draw_arc(at, cell * 2.1, 0.0, TAU, 24, color.lightened(0.3), maxf(cell * 0.5, 2.0), true)
		SoftBrush.disc(self, at, cell * (0.8 + 0.15 * beat), color.lightened(0.5))


func _draw_tips(sim: DishSim, cell: float) -> void:
	var hot: Color = Palette.MYCELIUM_HOT
	var full: float = maxf(sim.params.tip_life, 1.0)
	for tip: int in sim.tip_count:
		var at: Vector2 = view.grid_to_local(Vector2(sim.tip_x[tip], sim.tip_y[tip]))
		var strength: float = clampf(sim.tip_life[tip] / full, 0.15, 1.0)
		# Only tips that push into bare agar shine; those crossing old growth stay quiet.
		var ahead: Vector2 = Vector2(sim.tip_x[tip], sim.tip_y[tip])
		ahead += Vector2.RIGHT.rotated(sim.tip_dir[tip]) * 2.5
		if sim.grid.kind[DishGrid.index_of(ahead.x, ahead.y)] == DishGrid.MYCELIUM:
			_glow_at(at, cell * 1.3, Color(hot, 0.22 * strength))
			continue
		_glow_at(at, cell * (1.6 + 1.6 * strength), Color(hot, 0.55 + 0.4 * strength))


func _draw_spores(sim: DishSim, cell: float) -> void:
	if sim.phase == DishSim.Phase.ENDED:
		return
	var spores: SporeCloud = sim.spores
	for spore: int in spores.count:
		var progress: float = spores.progress_of(spore)
		var ground: Vector2 = view.grid_to_local(spores.position_of(spore))
		var reach: float = spores.from[spore].distance_to(spores.to[spore]) * cell
		var at: Vector2 = ground - Vector2(0.0, sin(progress * PI) * reach * 0.28)
		var large: float = 2.6 if spores.heavy[spore] != 0 else 1.0
		SoftBrush.disc(self, ground, cell * 0.8 * large, Color(0.0, 0.0, 0.0, 0.35))
		_glow_at(at, cell * 4.0 * large, Color(Palette.SPORE, 0.8))
		SoftBrush.disc(self, at, cell * 0.9 * large, Palette.SPORE)


## Sap drops swing out to the side and speed up toward the edge.
func _draw_beads(cell: float) -> void:
	var color: Color = Palette.ACCENT_BRIGHT
	for index: int in _bead_from.size():
		var share: float = clampf(_bead_age[index] / BEAD_SECONDS, 0.0, 1.0)
		var from: Vector2 = _bead_from[index]
		var to: Vector2 = _bead_to[index]
		var bend: Vector2 = (to - from).orthogonal() * (0.18 if index % 2 == 0 else -0.18)
		for tail: int in 6:
			var at_share: float = clampf(share * share * 1.1 - float(tail) * 0.03, 0.0, 1.0)
			var spot: Vector2 = from.lerp(to, at_share) + bend * sin(at_share * PI)
			var size_cells: float = 2.4 - float(tail) * 0.3
			var glow: Color = Color(color.lightened(0.3), 0.6 - float(tail) * 0.1)
			_glow_at(view.grid_to_local(spot), cell * size_cells, glow)


func _draw_effects(cell: float) -> void:
	for index: int in _zap_from.size():
		var fade: float = 1.0 - _zap_age[index] / 0.4
		var from: Vector2 = view.grid_to_local(_zap_from[index])
		var to: Vector2 = view.grid_to_local(_zap_to[index])
		SoftBrush.line(self, from, to, Color(Palette.nutrient(), fade * 0.5), cell * 3.0 * fade)
		SoftBrush.line(self, from, to, Color(1.0, 1.0, 1.0, fade), cell * 0.9)
	for index: int in _ring_at.size():
		var share: float = _ring_age[index] / _ring_life[index]
		var eased: float = 1.0 - pow(1.0 - share, 3.0)
		var at: Vector2 = view.grid_to_local(_ring_at[index])
		var color: Color = Color(_ring_color[index], _ring_color[index].a * (1.0 - share))
		if _ring_soft[index] != 0:
			_glow_at(
				at, _ring_size[index] * cell * (0.7 + 0.3 * eased), Color(color, color.a * 0.7)
			)
			continue
		var radius: float = maxf(_ring_size[index] * eased * cell, 1.0)
		var segments: int = clampi(int(radius * 0.4), 24, 160)
		draw_arc(at, radius, 0.0, TAU, segments, color, maxf(cell * (1.4 - share), 1.5), true)
	for index: int in _spark_at.size():
		var share: float = _spark_age[index] / _spark_life[index]
		var at: Vector2 = view.grid_to_local(_spark_at[index])
		_glow_at(at, cell * (2.2 - 1.4 * share), Color(_spark_color[index], 1.0 - share))
	if _trail.size() >= 2:
		var blade: float = view.sim.params.blade
		for index: int in range(1, _trail.size()):
			var fade: float = 1.0 - _trail_age[index] / TRAIL_SECONDS
			var from: Vector2 = view.grid_to_local(_trail[index - 1])
			var to: Vector2 = view.grid_to_local(_trail[index])
			SoftBrush.line(
				self, from, to, Color(Palette.negative(), fade * 0.45), cell * 3.2 * fade * blade
			)
			SoftBrush.line(
				self, from, to, Color(1.0, 1.0, 1.0, fade), cell * 0.9 * fade * blade + 1.0
			)
	for index: int in _text.size():
		var share: float = _text_age[index] / TEXT_SECONDS
		var rise: float = (1.0 - pow(1.0 - share, 2.0)) * cell * 9.0
		var grow: float = 1.0 + 0.2 * maxf(0.0, 1.0 - share * 6.0)
		var font_size: int = int(float(_text_size[index]) * grow * cell / 4.7)
		var at: Vector2 = view.grid_to_local(_text_at[index]) - Vector2(0.0, rise + cell * 4.0)
		var width: float = (
			_font.get_string_size(_text[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		var alpha: float = clampf((1.0 - share) * 2.5, 0.0, 1.0)
		var origin: Vector2 = at - Vector2(width * 0.5, 0.0)
		draw_string_outline(
			_font,
			origin,
			_text[index],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			maxi(font_size / 4, 4),
			Color(0.0, 0.05, 0.04, alpha * 0.85)
		)
		draw_string(
			_font,
			origin,
			_text[index],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color(_text_color[index], alpha)
		)


## Teaching marker: a ring that closes on the spot, or a blade that runs along the stroke.
func _draw_marker(cell: float) -> void:
	if not has_marker():
		return
	var beat: float = 0.5 if Juice.reduced_motion else fmod(_time * 0.9, 1.0)
	if has_spot():
		var at: Vector2 = view.grid_to_local(marker)
		var radius: float = _marker_radius * cell
		draw_arc(at, radius * 1.2, 0.0, TAU, 40, Color(Color.WHITE, 0.9), 4.0, true)
		draw_arc(at, radius * lerpf(3.0, 1.2, beat), 0.0, TAU, 48, Color(1, 1, 1, beat), 4.0, true)
		return
	var from: Vector2 = view.grid_to_local(marker_cut[0])
	var to: Vector2 = view.grid_to_local(marker_cut[1])
	from = from.lerp(to, -0.25)
	to = to.lerp(from, -0.2)
	draw_dashed_line(from, to, Color.BLACK, 12.0, 18.0)
	draw_dashed_line(from, to, Color.WHITE, 5.0, 18.0)
	var blade: Vector2 = from.lerp(to, beat)
	_glow_at(blade, cell * 5.0, Color(Color.WHITE, 0.9))
	SoftBrush.disc(self, blade, cell * 1.3, Color.WHITE)


func _draw_pointer(sim: DishSim, cell: float) -> void:
	if pointer == Pointer.HIDDEN:
		return
	var at: Vector2 = view.grid_to_local(pointer_grid)
	var beat: float = 0.0 if Juice.reduced_motion else fmod(_time, 1.0)
	match pointer:
		Pointer.DROP, Pointer.DROP_BLOCKED:
			var ok: bool = pointer == Pointer.DROP
			var color: Color = Palette.ACCENT_BRIGHT if ok else Palette.negative()
			_glow_at(at, cell * 9.0, Color(color, 0.35))
			draw_arc(
				at, cell * (3.0 + 2.0 * beat), 0.0, TAU, 32, Color(color, 1.0 - beat), 2.5, true
			)
			draw_arc(at, cell * 3.0, 0.0, TAU, 32, color, 2.5, true)
			SoftBrush.disc(self, at, cell * 0.9, color)
		Pointer.STEER:
			var color: Color = Palette.ACCENT_BRIGHT
			_glow_at(at, cell * 12.0, Color(Palette.ACCENT, 0.3))
			var wide: float = 34.0 if sim.params.steer_radius > DishGrid.RADIUS else 16.0
			for ring: int in 3:
				var phase: float = fmod(_time * 0.45 + float(ring) / 3.0, 1.0)
				var radius: float = cell * lerpf(wide, 3.0, phase)
				draw_arc(at, radius, 0.0, TAU, 40, Color(color, phase * 0.45), 2.5, true)
			SoftBrush.disc(self, at, cell * 1.0, color)
		Pointer.CUT:
			SoftBrush.disc(self, at, cell * 1.2, Color.WHITE)
			_glow_at(at, cell * 6.0, Color(Palette.negative(), 0.5))
		Pointer.BURST:
			var color: Color = Palette.SPORE
			var radius: float = sim.params.burst_radius * cell
			for dash: int in 12:
				var from_angle: float = TAU * float(dash) / 12.0 + _time * 1.5
				draw_arc(at, radius, from_angle, from_angle + 0.3, 6, color, 3.0, true)
			_glow_at(at, radius * 1.8, Color(color, 0.25))
		Pointer.IDLE:
			draw_arc(at, cell * 2.6, 0.0, TAU, 28, Color(Palette.TEXT, 0.75), 2.0, true)
			SoftBrush.disc(self, at, cell * 0.6, Color(Palette.TEXT, 0.9))
	if pointer != Pointer.DROP and pointer != Pointer.DROP_BLOCKED:
		var energy_color: Color = Palette.ACCENT if pointer_energy > 0.25 else Palette.negative()
		var from_angle: float = -PI * 0.5
		var radius: float = cell * 4.6
		draw_arc(at, radius, 0.0, TAU, 32, Color(0.0, 0.0, 0.0, 0.35), 4.0, true)
		if pointer_energy > 0.01:
			draw_arc(
				at,
				radius,
				from_angle,
				from_angle + TAU * pointer_energy,
				32,
				energy_color,
				4.0,
				true
			)
