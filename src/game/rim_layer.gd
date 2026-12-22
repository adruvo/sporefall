class_name RimLayer
extends Control
## The rim of the dish is its clock. In a run it shows quietly how much is covered and where
## the next mark is. When the dish makes its last stand the same ring turns to gold and
## closes, and in the lab it points at the machine whose turn it is.

const HALF_ARC: float = 0.62
const GAP: float = 2.6

var view: DishView

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += 0.0 if Juice.reduced_motion else delta
	if view != null and view.fresh:
		queue_redraw()


func _draw() -> void:
	if view == null or view.sim == null or not view.overlay.show_ring:
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	var center: Vector2 = view.grid_to_local(Vector2(DishGrid.CENTER, DishGrid.CENTER))
	var radius: float = (DishGrid.CENTER + GAP) * cell
	if sim.stand.is_active() and not sim.consumed:
		_draw_stand(sim, center, radius, cell)
		return
	_draw_progress(sim, center, radius, cell)
	if sim.hazards.shifts.is_active() and sim.phase == DishSim.Phase.RUNNING:
		_draw_shift(sim, center, radius, cell)


## Thin and dim: the colony is the picture, this is its frame. Only the next mark is bright.
func _draw_progress(sim: DishSim, center: Vector2, radius: float, cell: float) -> void:
	var width: float = maxf(cell * 0.55, 2.0)
	draw_arc(center, radius, 0.0, TAU, 96, Color(Palette.OUTLINE, 0.45), width, true)
	var share: float = 1.0 if sim.consumed else sim.grid.coverage()
	var start: float = -PI * 0.5
	var color: Color = Palette.mycelium(sim.spec.dish)
	if share > 0.001:
		var points: int = maxi(int(96.0 * share), 4)
		var ink: Color = Color(color, 1.0 if sim.consumed else 0.5)
		draw_arc(center, radius, start, start + TAU * share, points, ink, width, true)
	var reached: float = maxf(view.overlay.best, share)
	var next: float = DishGoals.next_after(reached)
	for step: float in DishGoals.STEPS:
		var is_next: bool = is_equal_approx(step, next)
		var ink: Color = Color(color if reached >= step else Palette.OUTLINE_BRIGHT, 0.6)
		var reach: float = cell * (2.0 if is_next else 0.9)
		if is_next:
			ink = Color.WHITE
		var out: Vector2 = Vector2.RIGHT.rotated(start + TAU * step)
		var from: Vector2 = center + out * (radius - reach)
		SoftBrush.line(self, from, center + out * (radius + reach), ink, maxf(cell * 0.7, 2.0))


## The one ring that matters now: gold while it closes, red and still while it waits.
func _draw_stand(sim: DishSim, center: Vector2, radius: float, cell: float) -> void:
	var holds: bool = sim.stand.is_holding
	var color: Color = Palette.nutrient() if holds else Palette.negative()
	var beat: float = 0.5 + 0.5 * sin(_time * (7.0 if holds else 14.0))
	var width: float = maxf(cell * 1.9, 6.0)
	draw_arc(center, radius, 0.0, TAU, 128, Color(0.0, 0.0, 0.0, 0.6), width * 1.5, true)
	draw_arc(center, radius, 0.0, TAU, 128, Color(color, 0.16 + 0.14 * beat), width, true)
	var share: float = sim.stand.progress()
	if share <= 0.002:
		return
	var start: float = -PI * 0.5
	var end: float = start + TAU * share
	var points: int = maxi(int(128.0 * share), 4)
	draw_arc(center, radius, start, end, points, Color(color, 0.25), width * 2.6, true)
	draw_arc(center, radius, start, end, points, color, width, true)
	draw_arc(center, radius, start, end, points, color.lightened(0.6), width * 0.3, true)
	var head: Vector2 = center + Vector2.RIGHT.rotated(end) * radius
	SoftBrush.disc(self, head, width * (0.9 + 0.3 * beat), Color.WHITE)


## An arc in the color of the machine. It grows out of the socket while the machine warms up
## and shrinks back into it while it works.
func _draw_shift(sim: DishSim, center: Vector2, radius: float, cell: float) -> void:
	var shifts: LabShifts = sim.hazards.shifts
	var works: bool = shifts.current >= 0
	var machine: int = shifts.current if works else shifts.coming
	if machine < 0:
		return
	var share: float = 1.0 - shifts.progress() if works else shifts.progress()
	var spot: Vector2 = sim.hazards.lines.socket(machine)
	var angle: float = (spot - Vector2(DishGrid.CENTER, DishGrid.CENTER)).angle()
	var half: float = maxf(HALF_ARC * share, 0.02)
	var color: Color = HazardLayer.machine_color(machine)
	var width: float = maxf(cell * (2.2 if works else 1.3), 4.0)
	draw_arc(center, radius, angle - half, angle + half, 48, Color(color, 0.25), width * 2.4, true)
	draw_arc(center, radius, angle - half, angle + half, 48, color, width, true)
