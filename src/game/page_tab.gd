class_name PageTab
extends Button
## One objective of the microscope: a page of the mutation web. Shows the dish it belongs to
## as a small colony, a lock while the dish is unknown and a dot when something can be grown.

var page: int = 0
var chosen: bool = false
var offers: bool = false
## The dish of this page has not been reached. The page can be looked at all the same.
var sealed: bool = false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(88.0, 88.0)
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for style: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(style, empty)


func show_state(is_chosen: bool, has_offers: bool, locked: bool) -> void:
	chosen = is_chosen
	offers = has_offers
	sealed = locked
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.42
	var life: Color = Palette.mycelium(page)
	draw_circle(middle + Vector2(2.0, 5.0), radius, Color(0, 0, 0, 0.5), true, -1.0, true)
	draw_circle(middle, radius, Color("15262a"), true, -1.0, true)
	if sealed:
		_draw_sealed(middle, radius, life)
		return
	draw_circle(middle, radius * 0.8, Palette.agar(page), true, -1.0, true)
	for arm: int in 7:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 7.0 + float(page))
		var tip: Vector2 = middle + out * radius * (0.5 + 0.2 * float(arm % 2))
		draw_line(middle, tip, life.darkened(0.1 if chosen else 0.4), 4.0, true)
		draw_circle(tip, 3.5, Palette.mycelium_hot(page).darkened(0.0 if chosen else 0.35))
	draw_circle(middle, radius * 0.24, Palette.mycelium_hot(page), true, -1.0, true)
	var edge: Color = life if chosen else Palette.OUTLINE_BRIGHT.darkened(0.3)
	if is_hovered() and not chosen:
		edge = life.darkened(0.2)
	draw_arc(middle, radius, 0.0, TAU, 48, edge, 5.0 if chosen else 2.5, true)
	draw_arc(middle, radius * 0.72, PI * 1.1, PI * 1.5, 16, Color(1, 1, 1, 0.22), 4.0, true)
	if offers:
		var dot: Vector2 = middle + Vector2(radius * 0.74, -radius * 0.74)
		draw_circle(dot, 11.0, Palette.BACKGROUND_DEEP, true, -1.0, true)
		draw_circle(dot, 7.5, Palette.nutrient(), true, -1.0, true)


## The color of the dish shines through the dark glass, a lock sits in front of it.
func _draw_sealed(middle: Vector2, radius: float, life: Color) -> void:
	draw_circle(middle, radius * 0.8, Palette.agar(page).darkened(0.35), true, -1.0, true)
	for halo: int in 3:
		draw_circle(middle, radius * (0.7 - 0.16 * float(halo)), Color(life, 0.1), true, -1.0, true)
	var edge: Color = life if chosen else life.darkened(0.45)
	draw_arc(middle, radius, 0.0, TAU, 40, edge, 5.0 if chosen else 2.5, true)
	draw_arc(middle + Vector2(0.0, -4.0), 8.0, PI, TAU, 16, Palette.TEXT_DIM, 3.5, true)
	draw_rect(Rect2(middle + Vector2(-11.0, -3.0), Vector2(22.0, 17.0)), Palette.TEXT_DIM)
