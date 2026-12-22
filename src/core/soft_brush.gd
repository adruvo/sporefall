class_name SoftBrush
extends RefCounted
## Round dots and lines with smooth edges, as pieces of one small texture. The engine draws
## every antialiased circle or line as a drawing of its own; pieces of the same texture go
## into one, and a full dish has hundreds of them.

## Discs in the texture, by radius in pixels. The next larger one is scaled down a little.
const RADII: PackedFloat32Array = [4.0, 8.0, 16.0, 32.0, 64.0]
## Empty pixels around a disc.
const EDGE: float = 2.0
const COMB_PIXELS: int = 48

static var _atlas: ImageTexture
## Left edge of every disc in the texture.
static var _left: PackedFloat32Array = PackedFloat32Array()


static func disc(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	var level: int = level_for(radius)
	if level < 0:
		canvas.draw_circle(at, radius, color, true, -1.0, true)
		return
	var side: float = (RADII[level] + EDGE) * 2.0
	var half: float = side * 0.5 * radius / RADII[level]
	canvas.draw_texture_rect_region(
		texture(),
		Rect2(at.x - half, at.y - half, half * 2.0, half * 2.0),
		Rect2(_left[level], 0.0, side, side),
		color
	)


## A line with flat ends: a thin slice through the middle of a disc, pulled long.
static func line(
	canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float
) -> void:
	var level: int = level_for(width * 0.5)
	if level < 0:
		canvas.draw_line(from, to, color, width, true)
		return
	var side: float = (RADII[level] + EDGE) * 2.0
	var half: float = side * 0.5 * width * 0.5 / RADII[level]
	canvas.draw_set_transform(from, (to - from).angle())
	canvas.draw_texture_rect_region(
		texture(),
		Rect2(0.0, -half, from.distance_to(to), half * 2.0),
		Rect2(_left[level] + side * 0.5 - 0.5, 0.0, 1.0, side),
		color
	)
	canvas.draw_set_transform(Vector2.ZERO)


## The disc that fits a radius, -1 when it is too large for the texture.
static func level_for(radius: float) -> int:
	for level: int in RADII.size():
		if radius <= RADII[level]:
			return level
	return -1


static func texture() -> ImageTexture:
	if _atlas == null:
		_atlas = _paint()
	return _atlas


static func _paint() -> ImageTexture:
	_left.clear()
	var width: float = 0.0
	for radius: float in RADII:
		_left.append(width)
		width += (radius + EDGE) * 2.0
	var height: int = int((RADII[RADII.size() - 1] + EDGE) * 2.0)
	var image: Image = Image.create_empty(int(width), height, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	for level: int in RADII.size():
		var middle: float = RADII[level] + EDGE
		for y: int in int(middle * 2.0):
			for x: int in int(middle * 2.0):
				var away: float = Vector2(float(x) + 0.5 - middle, float(y) + 0.5 - middle).length()
				var alpha: float = clampf(RADII[level] + 0.5 - away, 0.0, 1.0)
				if alpha > 0.0:
					image.set_pixel(int(_left[level]) + x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


## One sealed cell of honey: a dark hexagon with a lit edge and a dot. One picture for all of
## them, because a full mat holds dozens.
static func comb() -> ImageTexture:
	var image: Image = Image.create_empty(COMB_PIXELS, COMB_PIXELS, false, Image.FORMAT_RGBA8)
	var middle: float = float(COMB_PIXELS - 1) * 0.5
	for y: int in COMB_PIXELS:
		for x: int in COMB_PIXELS:
			var from: Vector2 = Vector2(float(x) - middle, float(y) - middle) / middle
			var side: float = absf(from.y)
			for turn: int in [-1, 1]:
				side = maxf(
					side, absf(from.dot(Vector2.from_angle(PI * 0.5 + float(turn) * PI / 3)))
				)
			var edge: float = smoothstep(0.5, 0.56, side)
			var dot: float = 1.0 - smoothstep(0.22, 0.3, from.length())
			var light: float = 0.28 + 0.42 * edge + 0.47 * dot
			var alpha: float = 1.0 - smoothstep(0.7, 0.76, side)
			image.set_pixel(x, y, Color(light, light, light, alpha))
	return ImageTexture.create_from_image(image)
