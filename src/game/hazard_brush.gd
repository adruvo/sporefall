class_name HazardBrush
extends RefCounted
## How the enemies of the later dishes look, wherever they are drawn: the needle of the
## injector and the rod shaped swimmers. Everything is in local pixels, cell is one grid cell.

const TAIL_POINTS: int = 7
const NEEDLE_LENGTH: float = 34.0
const STEEL: Color = Color("cfdde2")


## Which way a needle leans that comes down on a spot of the grid: from outside, over the top.
static func needle_lean(spot: Vector2) -> Vector2:
	var away: Vector2 = (spot - Vector2(DishGrid.CENTER, DishGrid.CENTER)).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	return away.lerp(Vector2(0.6, -0.8), 0.5).normalized()


## The injector swings in from the rim and its tip goes down on the marked spot.
static func needle(
	canvas: CanvasItem, at: Vector2, away: Vector2, share: float, cell: float
) -> void:
	var ease_in: float = share * share
	var tip: Vector2 = at + away * cell * lerpf(20.0, 0.0, ease_in)
	var hub: Vector2 = tip + away * cell * NEEDLE_LENGTH * 0.45
	var end: Vector2 = tip + away * cell * NEEDLE_LENGTH
	var drop: Vector2 = Vector2(cell * 2.0, cell * 3.0) * (1.2 - ease_in)
	var side: Vector2 = away.orthogonal() * cell
	if side.dot(Vector2(-0.6, -0.8)) < 0.0:
		side = -side
	SoftBrush.line(canvas, tip + drop, end + drop, Color(0, 0, 0, 0.3), cell * 3.0)
	SoftBrush.line(canvas, tip, hub, STEEL.darkened(0.5), maxf(cell * 0.9, 2.2))
	SoftBrush.line(canvas, tip + side * 0.12, hub + side * 0.12, STEEL, maxf(cell * 0.35, 1.0))
	# The glass barrel: dark edge, the virus in it, a lit side and a shaded one.
	SoftBrush.line(canvas, hub, end, STEEL.darkened(0.7), cell * 5.6)
	SoftBrush.line(canvas, hub, end, Palette.SICK.darkened(0.6), cell * 4.4)
	SoftBrush.line(
		canvas, hub + side * 0.5, end + side * 0.5, Palette.SICK.darkened(0.3), cell * 2.6
	)
	SoftBrush.line(canvas, hub + side * 1.4, end + side * 1.4, Color(1, 1, 1, 0.55), cell * 0.5)
	SoftBrush.line(canvas, hub - side * 1.7, end - side * 1.7, Color(1, 1, 1, 0.12), cell * 0.4)
	for mark: int in 5:
		var on: Vector2 = hub.lerp(end, 0.2 + 0.15 * float(mark))
		SoftBrush.line(canvas, on - side * 1.8, on - side * 0.6, Color(STEEL, 0.7), cell * 0.3)
	SoftBrush.line(canvas, hub - side * 3.2, hub + side * 3.2, STEEL.darkened(0.45), cell * 1.4)
	SoftBrush.line(canvas, hub - side * 2.6, hub + side * 3.0, STEEL, cell * 0.6)


## A rod shaped bacterium. beat moves its tail, eats draws the bite around its head.
static func swimmer(
	canvas: CanvasItem, at: Vector2, dir: Vector2, beat: float, cell: float, eats: bool
) -> void:
	var color: Color = Palette.rival()
	var side: Vector2 = dir.orthogonal()
	var tail: PackedVector2Array = PackedVector2Array()
	for point: int in TAIL_POINTS:
		var share: float = float(point) / float(TAIL_POINTS - 1)
		var wave: float = sin(beat - share * 7.0) * share * cell * 1.6
		tail.append(at - dir * cell * (2.0 + share * 6.5) + side * wave)
	canvas.draw_polyline(tail, color.lightened(0.2), maxf(cell * 0.45, 1.5), true)
	var head: Vector2 = at + dir * cell * 1.9
	var rear: Vector2 = at - dir * cell * 1.9
	var under: Vector2 = Vector2(1.5, 3.0)
	_capsule(canvas, rear + under, head + under, cell * 2.2, Color(0, 0, 0, 0.35))
	_capsule(canvas, rear, head, cell * 2.2, Color(0.2, 0.0, 0.12))
	_capsule(canvas, rear, head, cell * 1.75, color)
	var light: Vector2 = -Vector2(0.5, 0.7) * cell * 0.7
	_capsule(canvas, rear + light, head + light, cell * 0.5, color.lightened(0.6))
	if eats:
		var from: float = beat * 0.2
		canvas.draw_arc(at, cell * 5.4, from, from + 4.4, 20, Color(color, 0.8), 2.5, true)


static func _capsule(
	canvas: CanvasItem, from: Vector2, to: Vector2, radius: float, color: Color
) -> void:
	canvas.draw_line(from, to, color, radius * 2.0)
	SoftBrush.disc(canvas, from, radius, color)
	SoftBrush.disc(canvas, to, radius, color)


## A sun bloom from above: two wreaths of pointed petals around a heap of stamens. Closed they
## lie together as a bud.
static func bloom(canvas: CanvasItem, at: Vector2, radius: float, open: float, turn: float) -> void:
	var color: Color = Palette.nutrient()
	if open > 0.0:
		SoftBrush.disc(canvas, at, radius * 2.1, Color(color, 0.16 * open))
	# All petals go to the card as one piece: a chamber full of blooms stays cheap.
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var order: PackedInt32Array = PackedInt32Array()
	for wreath: int in 2:
		var petals: int = 9 - 2 * wreath
		var long: float = radius * lerpf(0.75, 1.6 - 0.5 * float(wreath), open)
		var wide: float = radius * lerpf(0.2, 0.36 - 0.06 * float(wreath), open)
		var root: Color = color.darkened(lerpf(0.75, 0.5 - 0.15 * float(wreath), open))
		var tip: Color = color.darkened(0.5).lerp(color.lightened(0.12 + 0.2 * wreath), open)
		# The far side lies in the shade of the fold in the middle.
		var shade: Color = tip.darkened(0.28)
		var fold: Color = tip.lerp(root, 0.6)
		for index: int in petals:
			var out: Vector2 = Vector2.RIGHT.rotated(
				turn + TAU * (float(index) + 0.5 * wreath) / float(petals)
			)
			var side: Vector2 = out.orthogonal() * wide
			var end: Vector2 = at + out * long
			for half: float in [1.0, -1.0]:
				var first: int = points.size()
				var tone: Color = tip if half > 0.0 else shade
				var corners: PackedVector2Array = [
					at,
					at + out * long * 0.45 + side * half,
					at + out * long * 0.8 + side * 0.6 * half,
					end,
					at + out * long * 0.8,
				]
				points.append_array(corners)
				colors.append_array([root, tone, tone, tone, fold])
				for corner: int in [0, 1, 4, 1, 2, 4, 2, 3, 4]:
					order.append(first + corner)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), order, points, colors)
	SoftBrush.disc(canvas, at, radius * 0.4, color.darkened(0.6))
	for grain: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(turn + float(grain) * 2.4)
		var spot: Vector2 = at + out * radius * 0.11 * sqrt(float(grain)) * 1.1
		var tone: Color = Palette.SPORE if open > 0.3 else color.darkened(0.25)
		SoftBrush.disc(canvas, spot, radius * 0.1, tone)
