extends RefCounted
## The picture on the app icon: a glowing colony with branching threads.
## tools/build_icon.gd turns it into files. Keep the subject inside the middle 60 percent
## of the layer: launchers cut the rest away.


func background(size: int) -> Node:
	var rect: TextureRect = TextureRect.new()
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color("14524c"))
	gradient.set_color(1, Color("041012"))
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
	for arm: int in 7:
		_branch(art, Vector2.ZERO, TAU * arm / 7.0 - 0.3, 0.13, 0.026, 3)
	art.draw_circle(Vector2.ZERO, 0.092, Palette.MYCELIUM)
	art.draw_circle(Vector2.ZERO, 0.058, Palette.SPORE)


## One thread that forks until it is thin, with a bright tip.
static func _branch(
	art: Control, from: Vector2, angle: float, length: float, width: float, forks: int
) -> void:
	var to: Vector2 = from + Vector2.from_angle(angle) * length
	var color: Color = Palette.MYCELIUM.lerp(Palette.ACCENT_BRIGHT, 1.0 - forks / 3.0)
	art.draw_line(from, to, color, width)
	art.draw_circle(to, width * 0.5, color)
	if forks == 1:
		art.draw_circle(to, 0.013, Palette.SPORE)
		return
	for side: float in [-1.0, 1.0]:
		var turn: float = angle + side * 0.36
		_branch(art, to, turn, length * 0.62, width * 0.66, forks - 1)
