extends RefCounted
## The picture on the app icon: a dish of glass with a colony that has taken most of it, and
## the food it is about to reach. Few and heavy shapes, so it still reads at 16 pixels.
## tools/build_icon.gd turns it into files. Keep the subject inside the middle 60 percent
## of the layer: launchers cut the rest away.

const DISH: float = 0.298
const ARMS: int = 6


func background(size: int) -> Node:
	var rect: TextureRect = TextureRect.new()
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color("7a4c2a"))
	gradient.set_color(1, Color("1c0f08"))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.45)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 512
	texture.height = 512
	rect.texture = texture
	rect.size = Vector2(size, size)
	return rect


func foreground(size: int) -> Node:
	var art: Control = Control.new()
	art.size = Vector2(size, size)
	art.draw.connect(_draw_art.bind(art, float(size)))
	return art


static func _draw_art(art: Control, size: float) -> void:
	art.draw_set_transform(Vector2(size, size) * 0.5, 0.0, Vector2(size, size))
	var glass: Color = Palette.glass(0)
	_disc(art, Vector2(0.012, 0.022), DISH + 0.012, Color(0.0, 0.0, 0.0, 0.35))
	_disc(art, Vector2.ZERO, DISH, glass.darkened(0.35))
	_disc(art, Vector2.ZERO, DISH - 0.012, glass.lightened(0.25))
	_disc(art, Vector2.ZERO, DISH - 0.026, Color("062a30"))
	for ring: int in 12:
		var share: float = float(ring) / 12.0
		_disc(
			art, Vector2(-0.05, -0.06) * share, 0.262 * (1.0 - share), Color(0.1, 0.5, 0.5, 0.045)
		)
	_colony(art, 0.026, Palette.MYCELIUM.darkened(0.62))
	_colony(art, 0.012, Palette.MYCELIUM)
	_colony(art, -0.004, Palette.MYCELIUM.darkened(0.34))
	for arm: int in ARMS:
		_vein(art, arm)
	_disc(art, Vector2.ZERO, 0.075, Palette.MYCELIUM.lightened(0.35))
	_disc(art, Vector2.ZERO, 0.054, Palette.SPORE)
	var food: Vector2 = Vector2.RIGHT.rotated(-0.62) * 0.196
	for halo: int in 4:
		_disc(art, food, 0.078 - 0.01 * float(halo), Color(Palette.nutrient(), 0.12))
	_disc(art, food, 0.044, Palette.nutrient())
	_disc(art, food - Vector2(0.012, 0.014), 0.015, Color(1.0, 0.96, 0.85))
	art.draw_arc(Vector2.ZERO, DISH - 0.05, PI * 1.08, PI * 1.42, 40, Color(1, 1, 1, 0.5), 0.016)


static func _disc(art: Control, at: Vector2, radius: float, color: Color) -> void:
	art.draw_circle(at, radius, color)


## One body with broad lobes. It leaves a bay open where the food lies.
static func _colony(art: Control, grow: float, color: Color) -> void:
	var edge: PackedVector2Array = PackedVector2Array()
	for step: int in 180:
		var angle: float = TAU * float(step) / 180.0
		var lobe: float = 0.198 + 0.016 * cos((angle - 0.42) * float(ARMS))
		lobe += 0.008 * sin(angle * 17.0) + 0.004 * sin(angle * 31.0)
		var bay: float = exp(-pow(angle_difference(angle, -0.62) / 0.42, 2.0))
		edge.append(Vector2.RIGHT.rotated(angle) * (lobe * (1.0 - 0.44 * bay) + grow))
	art.draw_colored_polygon(edge, color)


static func _vein(art: Control, arm: int) -> void:
	var angle: float = 0.42 + TAU * float(arm) / float(ARMS)
	if absf(angle_difference(angle, -0.62)) < 0.3:
		return
	var from: Vector2 = Vector2.ZERO
	var dir: float = angle - 0.16
	for step: int in 4:
		var to: Vector2 = from + Vector2.from_angle(dir) * 0.044
		var width: float = 0.032 - 0.006 * float(step)
		art.draw_line(from, to, Palette.ACCENT_BRIGHT, width)
		art.draw_circle(to, width * 0.5, Palette.ACCENT_BRIGHT)
		from = to
		dir += 0.13
