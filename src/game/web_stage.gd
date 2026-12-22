class_name WebStage
extends Control
## The eyepiece of the microscope the mutation web is seen through: a dark glass field with
## a scale on its rim, the spore in the middle and the hyphae between the nodes.

const FLOW: float = 0.35

## Lines to draw: from, to, color, alive.
var links: Array[WebLink] = []
## Pairs of nodes that exclude each other, two points each.
var forks: PackedVector2Array = PackedVector2Array()
## Places of the nodes on a page that is not open yet.
var sealed: PackedVector2Array = PackedVector2Array()
var page: int = 0
var center: Vector2 = Vector2.ZERO
var radius: float = 500.0
## Size of the spore in the middle.
var unit: float = 118.0

var _time: float = 0.0


class WebLink:
	extends RefCounted
	var from: Vector2
	var to: Vector2
	var color: Color
	var alive: bool


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if Juice.reduced_motion:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var life: Color = Palette.mycelium(page)
	var glass: Color = Palette.glass(page)
	draw_circle(center + Vector2(8.0, 16.0), radius + 26.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(center, radius + 22.0, Color("0c1719"), true, -1.0, true)
	draw_arc(center, radius + 20.0, PI * 1.02, PI * 1.72, 80, Color(glass, 0.35), 2.5, true)
	draw_circle(center, radius, Palette.agar(page).darkened(0.35), true, -1.0, true)
	for ring: int in 6:
		var reach: float = radius * (1.0 - float(ring) * 0.15)
		draw_circle(center, reach, Color(life, 0.011), true, -1.0, true)
	for tick: int in 120:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(tick) / 120.0)
		var long: float = 20.0 if tick % 10 == 0 else 10.0
		var ink: Color = Color(glass, 0.4 if tick % 10 == 0 else 0.16)
		draw_line(
			center + out * (radius - 4.0), center + out * (radius - 4.0 - long), ink, 1.5, true
		)
	draw_arc(center, radius, 0.0, TAU, 128, Color(glass, 0.24), 3.0, true)
	for index: int in links.size():
		_hypha(links[index], index)
	for index: int in range(0, forks.size() - 1, 2):
		_fork_mark(forks[index], forks[index + 1])
	if not sealed.is_empty():
		_seal(life, glass)
		return
	_spore(life)


## Shapes behind frosted glass: something is there, and it moves.
func _seal(life: Color, glass: Color) -> void:
	for index: int in sealed.size():
		var at: Vector2 = sealed[index]
		var breath: float = 1.0 + 0.08 * sin(_time * 1.3 + float(index) * 1.9)
		draw_line(center, at, Color(life, 0.1), 16.0, true)
		draw_line(center, at, Color(life, 0.16), 5.0, true)
		for halo: int in 4:
			var reach: float = unit * (0.5 - 0.1 * float(halo)) * breath
			draw_circle(at, reach, Color(life, 0.07), true, -1.0, true)
		draw_arc(at, unit * 0.34, 0.0, TAU, 48, Color(glass, 0.3), 2.5, true)
	var size_px: float = minf(unit, 170.0) * 0.5
	draw_circle(center, size_px * 1.25, Color(0.0, 0.0, 0.0, 0.5), true, -1.0, true)
	draw_circle(center, size_px, life.darkened(0.72), true, -1.0, true)
	draw_arc(center, size_px, 0.0, TAU, 64, life, 4.0, true)
	var body: Rect2 = Rect2(center + Vector2(-0.36, -0.12) * size_px, Vector2(0.72, 0.56) * size_px)
	draw_arc(center + Vector2(0.0, -0.14) * size_px, size_px * 0.24, PI, TAU, 24, life, 7.0, true)
	draw_rect(body, life)
	draw_circle(body.get_center(), size_px * 0.08, life.darkened(0.75), true, -1.0, true)


## A thread that is never quite straight. Food runs along the living ones.
func _hypha(link: WebLink, index: int) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	var side: Vector2 = (link.to - link.from).orthogonal() * 0.09
	for step: int in 17:
		var share: float = float(step) / 16.0
		var bow: float = sin(share * PI) * sin(float(index) * 2.1 + share * 4.0)
		line.append(link.from.lerp(link.to, share) + side * bow)
	if not link.alive:
		draw_polyline(line, Color(Palette.OUTLINE_BRIGHT, 0.42), 3.0, true)
		return
	draw_polyline(line, Color(link.color, 0.16), 17.0, true)
	draw_polyline(line, link.color.darkened(0.15), 6.0, true)
	draw_polyline(line, link.color.lightened(0.5), 2.0, true)
	if Juice.reduced_motion:
		return
	var at: float = fposmod(_time * FLOW + float(index) * 0.37, 1.0) * 16.0
	var low: int = mini(int(at), 15)
	var food: Vector2 = line[low].lerp(line[low + 1], at - float(low))
	draw_circle(food, 9.0, Color(link.color.lightened(0.5), 0.3), true, -1.0, true)
	draw_circle(food, 4.5, Color.WHITE, true, -1.0, true)


## Two arrows between the sides of a fork: one or the other.
func _fork_mark(a: Vector2, b: Vector2) -> void:
	var along: Vector2 = (b - a).normalized()
	var room: float = (b - a).length()
	var from: Vector2 = a + along * room * 0.42
	var to: Vector2 = b - along * room * 0.42
	var wing: Vector2 = along.orthogonal() * 8.0
	var ink: Color = Color(Palette.TEXT, 0.75)
	draw_polyline(
		PackedVector2Array([from + along * 8.0 + wing, from, from + along * 8.0 - wing]),
		ink,
		3.0,
		true
	)
	draw_polyline(
		PackedVector2Array([to - along * 8.0 + wing, to, to - along * 8.0 - wing]), ink, 3.0, true
	)


func _spore(life: Color) -> void:
	var size_px: float = minf(unit, 140.0) * 0.42
	var breath: float = 1.0 + 0.03 * sin(_time * 1.7)
	draw_circle(center, size_px * 1.9 * breath, Color(life, 0.07), true, -1.0, true)
	draw_circle(center, size_px * 1.4 * breath, Color(life, 0.12), true, -1.0, true)
	draw_circle(center, size_px, life.darkened(0.62), true, -1.0, true)
	draw_circle(
		center - Vector2.ONE * size_px * 0.1, size_px * 0.78, life.darkened(0.42), true, -1.0, true
	)
	draw_arc(center, size_px, 0.0, TAU, 48, Palette.mycelium_hot(page), 4.0, true)
	draw_circle(center, size_px * 0.36, Palette.mycelium_hot(page), true, -1.0, true)
	draw_circle(
		center - Vector2.ONE * size_px * 0.42, size_px * 0.14, Color(1, 1, 1, 0.7), true, -1.0, true
	)
