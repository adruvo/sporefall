class_name ChamberLayer
extends Control
## The things only the UV chamber has, drawn between the dish shader and the overlay:
## parasol plates, sun blooms and the flash mark. Empty in every other dish.

const PETALS: int = 7

var view: DishView

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if view == null or view.sim == null:
		return
	if visible != view.sim.chamber.is_active():
		visible = view.sim.chamber.is_active()
	if visible:
		var shifts: LabShifts = view.sim.hazards.shifts
		var lamp: int = PowerLines.Machine.LAMP
		var asleep: bool = shifts.is_active() and shifts.current != lamp and shifts.coming != lamp
		modulate.a = move_toward(modulate.a, 0.3 if asleep else 1.0, delta * 2.0)
		_time += 0.0 if Juice.reduced_motion else delta
		if view.fresh:
			queue_redraw()


func _draw() -> void:
	if view == null or view.sim == null or not view.sim.chamber.is_active():
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	var fade: float = 1.0 - view.takeover
	_draw_lamp(sim, cell)
	for node: int in sim.content.node_count():
		if sim.content.node_bloom[node] != 0 and sim.node_alive[node] != 0 and fade > 0.05:
			_draw_bloom(sim, node, cell * fade)
	for shade: int in sim.content.shade_count():
		_draw_plate(sim, shade, cell)
	if sim.phase == DishSim.Phase.RUNNING and sim.chamber.flash_tick >= 0:
		_draw_flash_mark(sim, cell)


## The lamp itself: a small violet bulb over the middle with one beak per beam.
func _draw_lamp(sim: DishSim, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(Vector2(DishGrid.CENTER, DishGrid.CENTER))
	SoftBrush.disc(self, at, cell * 3.4, Color(0.0, 0.0, 0.0, 0.35))
	var on: bool = sim.chamber.width > 0.0
	for lamp: int in sim.spec.uv_lamps if on else 0:
		var angle: float = sim.chamber.angle + TAU * float(lamp) / float(sim.spec.uv_lamps)
		var out: Vector2 = Vector2.RIGHT.rotated(angle)
		var side: Vector2 = out.orthogonal() * cell * 1.3
		var beak: PackedVector2Array = PackedVector2Array(
			[at + side, at - side, at + out * cell * 4.6 - side, at + out * cell * 4.6 + side]
		)
		draw_colored_polygon(beak, Palette.LAMP.darkened(0.35))
	SoftBrush.disc(self, at, cell * 2.6, Palette.LAMP.darkened(0.55))
	draw_arc(
		at, cell * 2.6, 0.0, TAU, 28, Palette.glass(DishDefs.DISH_UV), maxf(cell * 0.4, 1.5), true
	)
	SoftBrush.disc(self, at, cell * 1.2, Color(0.9, 0.82, 1.0) if on else Color(0.2, 0.2, 0.22))


## A hexagonal foil plate. See-through, so the colony growing below stays visible.
func _draw_plate(sim: DishSim, shade: int, cell: float) -> void:
	var spot: Vector2 = Vector2(sim.content.shade_x[shade], sim.content.shade_y[shade])
	var at: Vector2 = view.grid_to_local(spot)
	var radius: float = sim.content.shade_radius[shade] * cell
	var turn: float = (spot - Vector2(DishGrid.CENTER, DishGrid.CENTER)).angle()
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 6:
		points.append(at + Vector2.RIGHT.rotated(turn + TAU * float(corner) / 6.0) * radius)
	draw_colored_polygon(points, Color(0.05, 0.04, 0.1, 0.5))
	var glass: Color = Palette.glass(DishDefs.DISH_UV)
	for corner: int in 6:
		var from: Vector2 = points[corner]
		var to: Vector2 = points[(corner + 1) % 6]
		var shine: float = maxf(
			(((from + to) * 0.5 - at).normalized()).dot(Vector2(-0.6, -0.8)), 0.0
		)
		SoftBrush.line(self, from, to, glass.darkened(0.55 - 0.55 * shine), maxf(cell * 0.7, 2.0))
		SoftBrush.line(self, at, from, Color(glass, 0.16), maxf(cell * 0.3, 1.0))
	SoftBrush.disc(self, at, cell * 0.9, glass.darkened(0.3))


## Closed it is a dim bud, open it is a bright flower with an arc for the time left.
func _draw_bloom(sim: DishSim, node: int, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(sim.content.node_position(node))
	var radius: float = sim.content.node_radius[node] * cell
	var left: int = sim.chamber.open_until[node] - sim.ticks
	var open: float = clampf(float(left) / 12.0, 0.0, 1.0)
	var color: Color = Palette.nutrient()
	var petal: Color = color.darkened(0.55).lerp(color.lightened(0.15), open)
	var turn: float = _time * 0.25 + float(node)
	if open > 0.0:
		SoftBrush.disc(self, at, radius * 2.1, Color(color, 0.16 * open))
	for index: int in PETALS:
		var out: Vector2 = Vector2.RIGHT.rotated(turn + TAU * float(index) / float(PETALS))
		var reach: float = radius * lerpf(0.45, 1.05, open)
		SoftBrush.disc(self, at + out * reach, radius * lerpf(0.3, 0.46, open), petal)
	var heart: Color = Palette.SPORE if open > 0.0 else color.darkened(0.3)
	SoftBrush.disc(self, at, radius * 0.5, heart)
	if open > 0.0:
		var total: float = float(UvChamber.BLOOM_TICKS + sim.params.bloom_ticks)
		var share: float = clampf(float(left) / total, 0.0, 1.0)
		draw_arc(at, radius * 1.9, -PI * 0.5, -PI * 0.5 + TAU * share, 40, color, 3.0, true)


func _draw_flash_mark(sim: DishSim, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(sim.chamber.flash_at)
	var share: float = sim.chamber.flash_progress(sim.ticks)
	draw_warning(self, at, UvChamber.FLASH_RADIUS * cell, share, cell)


## A closing ring of marks around a circle that something is about to happen to.
static func draw_warning(
	canvas: CanvasItem, at: Vector2, radius: float, share: float, cell: float
) -> void:
	var color: Color = Palette.negative()
	var width: float = maxf(cell * 0.8, 3.0)
	SoftBrush.disc(canvas, at, radius, Color(color, 0.12 + 0.3 * share))
	canvas.draw_arc(at, radius, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.6), width * 2.0, true)
	canvas.draw_arc(at, radius, 0.0, TAU, 64, color, width, true)
	var closing: float = radius * lerpf(1.9, 1.0, share)
	for tick: int in 4:
		var angle: float = TAU * float(tick) / 4.0 + PI * 0.25 + share * PI * 0.5
		canvas.draw_arc(at, closing, angle - 0.3, angle + 0.3, 12, color, width, true)
	var from: float = -PI * 0.5
	canvas.draw_arc(at, radius * 0.45, from, from + TAU * share, 32, color, width, true)
