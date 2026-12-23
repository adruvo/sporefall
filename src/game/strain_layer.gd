class_name StrainLayer
extends Control
## The pipette of the lab and the resistant strains it drops: the mark with its closing ring,
## the drop that hangs above it, and a crown around every strain core, so it never looks like
## an ordinary rival. Reads the sim, never changes it.

const CROWN: int = 9
const PIPETTE: float = 52.0

var view: DishView

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if view == null or view.sim == null:
		return
	var sim: DishSim = view.sim
	var busy: bool = sim.hazards.drops.is_marked() or sim.threats.strains_alive > 0
	if visible != busy:
		visible = busy
	if visible:
		_time += 0.0 if Juice.reduced_motion else delta
		if view.fresh:
			queue_redraw()


func _draw() -> void:
	if view == null or view.sim == null or view.takeover > 0.02:
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if _is_crowned(sim.threats, colony):
			_draw_crown(view.grid_to_local(sim.threats.core_position(colony)), cell)
	if sim.phase == DishSim.Phase.RUNNING and sim.hazards.drops.is_marked():
		_draw_pipette(sim, cell)


## The queen of the last stand is drawn by StandLayer.
static func _is_crowned(threats: DishThreats, colony: int) -> bool:
	return threats.is_colony_alive(colony) and threats.is_strain(colony) and colony != threats.queen


## White thorns around the core: the one thing on the dish that has to go first.
func _draw_crown(at: Vector2, cell: float) -> void:
	var color: Color = Palette.rival()
	SoftBrush.disc(self, at, cell * 5.6, Color(0.06, 0.0, 0.05, 0.72))
	for thorn: int in CROWN:
		var angle: float = TAU * float(thorn) / float(CROWN) + _time * 0.5
		var out: Vector2 = Vector2.RIGHT.rotated(angle)
		var side: Vector2 = out.orthogonal() * cell * 0.95
		var reach: float = cell * (7.4 + 0.5 * sin(_time * 5.0 + float(thorn)))
		draw_colored_polygon(
			PackedVector2Array(
				[at + out * cell * 4.4 + side, at + out * reach, at + out * cell * 4.4 - side]
			),
			Color.WHITE
		)
	draw_arc(at, cell * 4.5, 0.0, TAU, 40, Color.WHITE, maxf(cell * 0.7, 3.0), true)
	SoftBrush.disc(self, at, cell * 2.6, color)
	SoftBrush.disc(self, at - Vector2.ONE * cell * 0.7, cell * 0.8, color.lightened(0.7))


func _draw_pipette(sim: DishSim, cell: float) -> void:
	var drops: StrainDrops = sim.hazards.drops
	var at: Vector2 = view.grid_to_local(drops.mark_at)
	var share: float = drops.progress(sim.ticks)
	ChamberLayer.draw_warning(self, at, StrainDrops.MARK_RADIUS * cell, share, cell)
	var lean: Vector2 = Vector2(0.42, -0.91)
	if drops.mark_at.x > DishGrid.CENTER:
		lean.x = -lean.x
	var fall: float = clampf((share - 0.82) / 0.18, 0.0, 1.0)
	var tip: Vector2 = at + lean * cell * lerpf(26.0, 15.0, smoothstep(0.0, 0.5, share))
	var neck: Vector2 = tip + lean * cell * PIPETTE * 0.3
	var end: Vector2 = tip + lean * cell * PIPETTE
	var glass: Color = Palette.glass(sim.spec.dish)
	var color: Color = Palette.rival()
	var shadow: Vector2 = Vector2(cell * 3.0, cell * 5.0)
	SoftBrush.line(self, tip + shadow, end + shadow, Color(0, 0, 0, 0.35), cell * 4.0)
	SoftBrush.line(self, tip, neck, glass.darkened(0.35), cell * 1.6)
	SoftBrush.line(self, neck, end, Color(glass.darkened(0.6), 0.95), cell * 5.0)
	SoftBrush.line(self, neck, end, color.darkened(0.15), cell * 3.2)
	var side: Vector2 = lean.orthogonal() * cell * 1.4
	SoftBrush.line(self, neck + side, end + side, Color(1, 1, 1, 0.55), cell * 0.6)
	var drop_at: Vector2 = tip.lerp(at, fall * fall)
	var swell: float = cell * lerpf(0.8, 2.4, minf(share * 1.2, 1.0))
	SoftBrush.disc(self, drop_at, swell * 1.25, Color(0.1, 0.0, 0.06))
	SoftBrush.disc(self, drop_at, swell, color)
	SoftBrush.disc(self, drop_at - Vector2.ONE * swell * 0.35, swell * 0.3, Color.WHITE)
