class_name MovieBrush
extends Control
## What the small pictures of MutationMovie are drawn with: threads, mat, food, rivals,
## spores, ice and the machines, all measured in shares of the lane they stand in.

const LOOP: float = 3.4

var page: int = 0:
	set(value):
		page = value
		queue_redraw()
## Shows the danger of a sealed page instead of a mutation.
var sealed: bool = false:
	set(value):
		sealed = value
		queue_redraw()

var _time: float = 0.0
## Share of the loop that has played, 0 to 1.
var _t: float = 0.0
## Where the lane that is being drawn sits, and whether it has the mutation.
var _lane: Rect2
var _with: bool = false
var _life: Color
var _hot: Color


func _at(x: float, y: float = 0.5) -> Vector2:
	return _lane.position + _lane.size * Vector2(x, y)


func _unit() -> float:
	return _lane.size.y


func _disc(at: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.3:
		return
	draw_circle(at, radius, color, true, -1.0, true)
	# A little light in the upper left makes a ball of it.
	if radius > 4.0 and color.a > 0.9:
		var up: Vector2 = Vector2(-0.3, -0.36) * radius
		draw_circle(at + up, radius * 0.42, Color(color.lightened(0.45), 0.45), true, -1.0, true)


func _halo(at: Vector2, radius: float, color: Color) -> void:
	for ring: int in 3:
		_disc(at, radius * (1.0 + 0.5 * float(ring)), Color(color, 0.12))


## A thread from a share to another, with a bright tip. Straight or with a swing.
func _thread(
	from: Vector2, to: Vector2, grown: float, swing: float = 0.0, tip: bool = true
) -> Vector2:
	if grown <= 0.0:
		return from
	var line: PackedVector2Array = PackedVector2Array()
	var side: Vector2 = (to - from).orthogonal() * swing
	for step: int in 15:
		var share: float = float(step) / 14.0 * minf(grown, 1.0)
		line.append(from.lerp(to, share) + side * sin(share * PI))
	draw_polyline(line, Color(_life, 0.3), _unit() * 0.14, true)
	draw_polyline(line, _life, _unit() * 0.06, true)
	var head: Vector2 = line[line.size() - 1]
	if tip:
		_halo(head, _unit() * 0.06, _hot)
		_disc(head, _unit() * 0.045, _hot)
	return head


## A round patch of mat with a frayed edge: it lies on the gel, the light of the lab falls on its
## upper left, and its veins fork.
func _mat(at: Vector2, radius: float, color: Color = Color.TRANSPARENT) -> void:
	if radius < 1.0:
		return
	var tint: Color = _life if color.a == 0.0 else color
	var edge: PackedVector2Array = PackedVector2Array()
	var under: PackedVector2Array = PackedVector2Array()
	var shades: PackedColorArray = PackedColorArray()
	var fall: Vector2 = Vector2(0.06, 0.12) * radius
	for step: int in 36:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(step) / 36.0)
		var angle: float = out.angle()
		var fray: float = 1.0 + 0.09 * sin(angle * 5.0 + at.x) + 0.05 * sin(angle * 13.0 + at.y)
		edge.append(at + out * radius * fray)
		under.append(at + out * radius * fray * 1.05 + fall)
		var light: float = 0.5 + 0.5 * out.dot(Vector2(-0.6, -0.8))
		shades.append(tint.darkened(lerpf(0.72, 0.4, light)))
	draw_colored_polygon(under, Color(0.0, 0.0, 0.0, 0.35))
	draw_polygon(edge, shades)
	draw_circle(at, radius * 0.55, Color(tint, 0.14), true, -1.0, true)
	for vein: int in 6:
		var way: float = TAU * float(vein) / 6.0 + 0.4 + 0.25 * sin(float(vein) * 2.7)
		var knee: Vector2 = at + Vector2.RIGHT.rotated(way) * radius * 0.45
		var thick: float = maxf(radius * 0.07, 1.2)
		var glow: Color = tint.lightened(0.3)
		draw_line(at, knee, glow, thick, true)
		for turn: float in [-0.42, 0.38]:
			var end: Vector2 = knee + Vector2.RIGHT.rotated(way + turn) * radius * 0.42
			draw_line(knee, end, Color(glow, 0.7), thick * 0.6, true)
	draw_polyline(edge + PackedVector2Array([edge[0]]), Color(tint.lightened(0.15), 0.8), 1.6, true)


func _food(at: Vector2, share: float = 1.0) -> void:
	var color: Color = Palette.nutrient()
	_halo(at, _unit() * 0.1 * share, color)
	_disc(at, _unit() * 0.1 * share, color)


func _pay(at: Vector2, amount: int, since: float) -> void:
	if since <= 0.0:
		return
	var font: Font = get_theme_font("font", "HeaderLabel")
	var font_size: int = int(_unit() * 0.3)
	var spot: Vector2 = (
		at - Vector2(_unit() * 0.25, _unit() * (0.1 + 0.18 * minf(since * 3.0, 1.0)))
	)
	var tint: Color = Palette.nutrient()
	draw_string(font, spot, "+%d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _rival(at: Vector2, radius: float) -> void:
	_mat(at, radius, Palette.rival())
	if radius > _unit() * 0.08:
		_disc(at, _unit() * 0.07, Color(0.12, 0.0, 0.08))
		_disc(at, _unit() * 0.035, Palette.rival().lightened(0.6))


## A spore on its arc, or landed as a patch.
func _spore(from: Vector2, to: Vector2, share: float, patch: float = 0.14) -> void:
	if share <= 0.0:
		return
	if share >= 1.0:
		_mat(to, _unit() * patch * minf(1.0 + (share - 1.0) * 1.2, 1.6))
		return
	var at: Vector2 = from.lerp(to, share) - Vector2(0.0, sin(share * PI) * _unit() * 0.3)
	_halo(at, _unit() * 0.05, Palette.SPORE)
	_disc(at, _unit() * 0.05, Palette.SPORE)


func _hand(at: Vector2) -> void:
	for ring: int in 2:
		var share: float = fposmod(_time * 1.4 + float(ring) * 0.5, 1.0)
		draw_arc(
			at,
			_unit() * lerpf(0.34, 0.08, share),
			0.0,
			TAU,
			28,
			Color(1, 1, 1, share * 0.8),
			2.5,
			true
		)
	_disc(at, _unit() * 0.05, Color.WHITE)


func _vial(at: Vector2, share: float, color: Color, long: float = 1.4) -> void:
	var half: Vector2 = Vector2(_unit() * long * 0.5, 0.0)
	draw_line(at - half, at + half, Color("020708"), _unit() * 0.2, true)
	if share > 0.0:
		draw_line(at - half, at - half + half * 2.0 * minf(share, 1.0), color, _unit() * 0.12, true)
	draw_line(at - half - Vector2(0, 5), at + half - Vector2(0, 5), Color(1, 1, 1, 0.3), 2.0, true)


func _clock(at: Vector2, share: float) -> void:
	var radius: float = _unit() * 0.36
	_disc(at, radius, Color("020708"))
	draw_arc(at, radius, 0.0, TAU, 40, Palette.TEXT_DIM, 3.0, true)
	if share > 0.01:
		draw_arc(
			at,
			radius * 0.72,
			-PI * 0.5,
			-PI * 0.5 + TAU * share,
			40,
			Palette.TEXT,
			radius * 0.22,
			true
		)
	draw_line(at, at + Vector2.UP.rotated(TAU * share) * radius * 0.5, Palette.TEXT, 3.0, true)


## A crystal: flat facets around a raised top, each with its own light.
func _ice(at: Vector2, radius: float) -> void:
	if radius < 1.0:
		return
	var edge: PackedVector2Array = PackedVector2Array()
	for corner: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(corner) / 7.0 + 0.3)
		edge.append(at + out * radius * (1.0 if corner % 2 == 0 else 0.74))
	var top: Vector2 = at - Vector2(0.14, 0.2) * radius
	draw_circle(
		at + Vector2(0.08, 0.16) * radius, radius * 0.92, Color(0, 0, 0, 0.3), true, -1.0, true
	)
	for corner: int in 7:
		var from: Vector2 = edge[corner]
		var to: Vector2 = edge[(corner + 1) % 7]
		var out: Vector2 = ((from + to) * 0.5 - at).normalized()
		var light: float = 0.5 + 0.5 * out.dot(Vector2(-0.6, -0.8))
		var tone: Color = Palette.ICE.darkened(lerpf(0.62, 0.12, light))
		var rise: Color = tone.lightened(0.2)
		draw_polygon(
			PackedVector2Array([from, to, top.lerp(to, 0.45), top.lerp(from, 0.45)]),
			PackedColorArray([tone, tone, rise, rise])
		)
		draw_line(top.lerp(from, 0.45), from, Color(1, 1, 1, 0.35), 1.0, true)
	var crown: PackedVector2Array = PackedVector2Array()
	for corner: int in 7:
		crown.append(top.lerp(edge[corner], 0.45))
	draw_colored_polygon(crown, Palette.ICE.lightened(0.25))
	draw_polyline(edge + PackedVector2Array([edge[0]]), Color(1, 1, 1, 0.55), 1.4, true)


func _swimmer(at: Vector2, dir: float, alive: bool = true) -> void:
	if not alive:
		return
	var out: Vector2 = Vector2.RIGHT.rotated(dir)
	var tail: PackedVector2Array = PackedVector2Array()
	for point: int in 7:
		var share: float = float(point) / 6.0
		var wave: float = sin(_time * 18.0 - share * 7.0) * share * _unit() * 0.08
		tail.append(at - out * _unit() * (0.1 + 0.32 * share) + out.orthogonal() * wave)
	draw_polyline(tail, Palette.rival().lightened(0.2), 2.5, true)
	draw_line(
		at - out * _unit() * 0.09, at + out * _unit() * 0.09, Palette.rival(), _unit() * 0.16, true
	)
	_disc(at + out * _unit() * 0.09, _unit() * 0.08, Palette.rival())
	_disc(at - out * _unit() * 0.09, _unit() * 0.08, Palette.rival())


## A cone of light with soft sides, brightest in the middle.
func _beam(x: float, wide: float) -> void:
	var top: float = _lane.position.y
	var low: float = _lane.end.y
	var middle: float = _at(x).x
	var half: float = _lane.size.x * wide * 0.5
	for side: float in [-1.0, 1.0]:
		for part: int in 2:
			var from: float = 0.0 if part == 0 else 0.55
			var to: float = 0.55 if part == 0 else 1.0
			var near: Color = Color(Palette.LAMP.lightened(0.25 * (1 - part)), 0.62 - 0.18 * part)
			var far: Color = Color(Palette.LAMP, 0.44 if part == 0 else 0.0)
			draw_polygon(
				PackedVector2Array(
					[
						Vector2(middle + half * 0.5 * from * side, top),
						Vector2(middle + half * 0.5 * to * side, top),
						Vector2(middle + half * to * side, low),
						Vector2(middle + half * from * side, low)
					]
				),
				PackedColorArray([near, far, far, near])
			)


func _flower(at: Vector2, open: float) -> void:
	HazardBrush.bloom(self, at, _unit() * 0.2, open, 0.3)


func _socket(at: Vector2, eaten: float) -> void:
	var dead: bool = eaten >= 1.0
	var color: Color = Color("4a4d52") if dead else Palette.LAMP.lightened(0.3)
	draw_line(at, Vector2(_lane.end.x, at.y), color.darkened(0.4), _unit() * 0.1)
	_disc(at, _unit() * 0.24, color.darkened(0.6))
	draw_arc(at, _unit() * 0.24, 0.0, TAU, 32, color, 4.0, true)
	if eaten > 0.0 and not dead:
		draw_arc(at, _unit() * 0.32, -PI * 0.5, -PI * 0.5 + TAU * eaten, 32, Color.WHITE, 5.0, true)


func _blade(from: Vector2, to: Vector2, share: float, wide: float = 1.0) -> void:
	if share <= 0.0 or share >= 1.0:
		return
	draw_line(
		from, from.lerp(to, share), Color(Palette.negative(), 0.4), _unit() * 0.12 * wide, true
	)
	draw_line(from, from.lerp(to, share), Color.WHITE, 3.0, true)


func _part(from: float, to: float) -> float:
	return clampf((_t - from) / (to - from), 0.0, 1.0)
