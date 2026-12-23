class_name StandLayer
extends Control
## What a dish throws at the colony in its last stand: the queen, the storm of flashes, the
## heads of the glaciers, the school, the two needles and the sockets that load up again.
## Reads the assault of the sim, never changes it.

const THORNS: int = 11
const DASHES: int = 9
const SHARDS: int = 9

var view: DishView

var _time: float = 0.0
## 0 to 1, how far the eye of the queen is open.
var _eye: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	if view == null or view.sim == null:
		return
	var sim: DishSim = view.sim
	var fights: bool = sim.stand.is_active() and sim.phase == DishSim.Phase.RUNNING
	if visible != fights:
		visible = fights
	if not fights:
		return
	_time += 0.0 if Juice.reduced_motion else delta
	var queen: StandQueen = sim.stand.assault as StandQueen
	if queen != null:
		_eye = move_toward(_eye, 0.0 if queen.is_stunned(sim.ticks) else 1.0, delta * 5.0)
	if view.fresh:
		queue_redraw()


func _draw() -> void:
	if view == null or view.sim == null or view.sim.stand.assault == null:
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	var assault: StandAssault = sim.stand.assault
	if assault is StandQueen:
		_draw_queen(sim, assault as StandQueen, cell)
	elif assault is StandFlashes:
		for mark: Vector3 in assault.warnings(sim):
			_warn(mark, StandFlashes.REACH, cell)
	elif assault is StandGlaciers:
		_draw_glaciers(assault as StandGlaciers, cell)
	elif assault is StandSchool:
		_draw_schools(sim, assault as StandSchool, cell)
	elif assault is StandPlague:
		for mark: Vector3 in assault.warnings(sim):
			var spot: Vector2 = Vector2(mark.x, mark.y)
			_warn(mark, StandPlague.REACH, cell)
			HazardBrush.needle(
				self, view.grid_to_local(spot), HazardBrush.needle_lean(spot), mark.z, cell
			)
	elif assault is StandRestart:
		for mark: Vector3 in assault.warnings(sim):
			_draw_load(assault as StandRestart, mark, cell)


func _warn(mark: Vector3, reach: float, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(Vector2(mark.x, mark.y))
	ChamberLayer.draw_warning(self, at, reach * cell, mark.z, cell)


## Her shadow grows while she falls. Down, she is an eye in a wreath of thorns; a blow shuts
## the eye and folds the thorns until she wakes.
func _draw_queen(sim: DishSim, queen: StandQueen, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(queen.at)
	for mark: Vector3 in queen.warnings(sim):
		var near: float = mark.z * mark.z
		var shadow: Vector2 = Vector2(9.0, 15.0) * cell * (1.0 - near)
		SoftBrush.disc(self, at + shadow, cell * lerpf(4.0, 9.0, near), Color(0, 0, 0, 0.45))
		_warn(mark, StandQueen.LANDING_RADIUS, cell)
	if queen.colony == 0:
		return
	var body: Color = Palette.rival()
	SoftBrush.disc(self, at + Vector2(1.0, 2.0) * cell, cell * 9.0, Color(0.0, 0.0, 0.0, 0.4))
	for ring: int in 2:
		var thorns: int = THORNS + ring * 4
		for thorn: int in thorns:
			var turn: float = _time * (0.16 if ring == 0 else -0.11)
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(thorn) / float(thorns) + turn)
			var reach: float = cell * lerpf(7.6, 11.5 - 2.2 * float(ring), _eye)
			var side: Vector2 = out.orthogonal() * cell * 1.5
			var light: float = 0.5 + 0.5 * out.dot(Vector2(-0.6, -0.8))
			var color: Color = body.darkened(0.55).lerp(Color.WHITE, light * (0.35 + 0.4 * ring))
			draw_colored_polygon(
				PackedVector2Array(
					[at + out * cell * 5.4 + side, at + out * reach, at + out * cell * 5.4 - side]
				),
				color
			)
	SoftBrush.disc(self, at, cell * 7.0, Color(0.1, 0.0, 0.07))
	SoftBrush.disc(self, at - Vector2(0.3, 0.5) * cell, cell * 6.2, body.darkened(0.35))
	SoftBrush.disc(self, at - Vector2(0.9, 1.3) * cell, cell * 4.6, body.darkened(0.1))
	_draw_eye(at, cell, body)


func _draw_eye(at: Vector2, cell: float, body: Color) -> void:
	var half: float = cell * 4.4
	if _eye < 0.08:
		SoftBrush.line(
			self, at - Vector2(half, 0.0), at + Vector2(half, 0.0), Color(0.08, 0.0, 0.05), cell
		)
		return
	var lids: PackedVector2Array = PackedVector2Array()
	for point: int in 24:
		var turn: float = TAU * float(point) / 24.0
		var tall: float = cell * 3.3 * _eye * absf(sin(turn)) ** 0.8 * signf(sin(turn))
		lids.append(at + Vector2(cos(turn) * half, tall))
	draw_colored_polygon(lids, Color(0.98, 0.93, 0.82))
	# She looks at the pointer: the one thing on the dish that knows the player is there.
	var look: Vector2 = (get_local_mouse_position() - at).limit_length(cell * 1.3)
	look.y *= 0.6
	var iris: float = cell * 2.3 * minf(_eye + 0.2, 1.0)
	SoftBrush.disc(self, at + look, iris, body.darkened(0.45))
	SoftBrush.disc(self, at + look, iris * 0.55, Color(0.05, 0.0, 0.03))
	SoftBrush.disc(self, at + look - Vector2.ONE * cell * 0.8, cell * 0.5, Color.WHITE)
	lids.append(lids[0])
	draw_polyline(lids, Color(0.08, 0.0, 0.05), maxf(cell * 0.6, 2.0), true)


## The head of a glacier: a cluster of ice blades that points where it goes, and dashes on the
## ground it is about to cover.
func _draw_glaciers(glaciers: StandGlaciers, cell: float) -> void:
	var color: Color = Palette.negative()
	for index: int in glaciers.angles.size():
		var spot: Vector2 = glaciers.head(index)
		var at: Vector2 = view.grid_to_local(spot)
		var inward: Vector2 = -Vector2.RIGHT.rotated(glaciers.angles[index])
		var stopped: bool = glaciers.heads[index] <= StandGlaciers.INNER
		for dash: int in 0 if stopped else 3:
			var from: Vector2 = at + inward * cell * (13.0 + 6.0 * float(dash))
			for side: float in [-1.0, 1.0]:
				var wing: Vector2 = (inward.orthogonal() * side - inward) * cell * 3.4
				var ink: Color = Color(color, 0.95 - 0.27 * float(dash))
				SoftBrush.line(self, from, from + wing, ink, maxf(cell * 1.0, 3.0))
		# Crystals stand along the front, which is round like the ice behind it, none like the next.
		for shard: int in SHARDS:
			var across: float = lerpf(-0.92, 0.92, float(shard) / float(SHARDS - 1))
			var odd: float = fposmod(sin(float(shard * 7 + index * 3)) * 43.7, 1.0)
			var back: float = across * across * 11.0 + 1.5
			var foot: Vector2 = at + inward.orthogonal() * across * StandGlaciers.HALF_WIDTH * cell
			foot -= inward * cell * back
			var lean: Vector2 = inward.rotated(across * 0.75 + (odd - 0.5) * 0.5)
			_draw_shard(foot, lean, cell * (4.6 + 4.0 * odd), cell * (1.5 + 0.7 * odd))


## One crystal: a lit face, a face in the shade, edges that catch the light.
func _draw_shard(foot: Vector2, dir: Vector2, tall: float, wide: float) -> void:
	var side: Vector2 = dir.orthogonal() * wide
	if side.dot(Vector2(-0.6, -0.8)) < 0.0:
		side = -side
	var tip: Vector2 = foot + dir * tall
	var neck: Vector2 = foot + dir * tall * 0.55
	var fall: Vector2 = Vector2(0.6, 1.0) * wide
	SoftBrush.line(self, foot + fall, tip + fall, Color(0.0, 0.02, 0.06, 0.4), wide * 1.6)
	var ice: Color = Palette.ICE
	var lit: PackedVector2Array = [foot + side, neck + side, tip, foot]
	var dim: PackedVector2Array = [foot, tip, neck - side, foot - side]
	draw_colored_polygon(lit, Color(ice.lightened(0.35), 0.95))
	draw_colored_polygon(dim, Color(ice.darkened(0.45), 0.95))
	var thin: float = maxf(wide * 0.14, 1.0)
	SoftBrush.line(self, foot + side, neck + side, Color(1.0, 1.0, 1.0, 0.75), thin)
	SoftBrush.line(self, neck + side, tip, Color(1.0, 1.0, 1.0, 0.9), thin)
	SoftBrush.line(self, tip, neck - side, Color(ice, 0.8), thin)
	SoftBrush.line(self, foot, tip, Color(1.0, 1.0, 1.0, 0.45), thin)


## The school and the stroke that would end it, in dashes, once it is on the dish.
func _draw_schools(sim: DishSim, assault: StandSchool, cell: float) -> void:
	for school: StandSchool.School in assault.schools:
		var dir: Vector2 = Vector2.RIGHT.rotated(school.dir)
		for index: int in school.alive.size():
			if school.alive[index] == 0:
				continue
			var spot: Vector2 = school.place(index)
			var beat: float = _time * 11.0 + float(index) * 1.3
			HazardBrush.swimmer(self, view.grid_to_local(spot), dir, beat, cell * 1.12, false)
		if sim.stand.assault.waves > 2:
			continue
		var line: PackedVector2Array = school.line()
		if line.is_empty():
			continue
		var from: Vector2 = view.grid_to_local(line[0].move_toward(line[1], -6.0))
		var to: Vector2 = view.grid_to_local(line[1].move_toward(line[0], -6.0))
		for dash: int in DASHES:
			var start: Vector2 = from.lerp(to, (float(dash) + 0.2) / float(DASHES))
			var end: Vector2 = from.lerp(to, (float(dash) + 0.75) / float(DASHES))
			SoftBrush.line(self, start, end, Color(1.0, 1.0, 1.0, 0.75), maxf(cell * 0.5, 2.0))


## A socket that loads: red closes around it, the grip of the colony closes inside in white.
func _draw_load(restart: StandRestart, mark: Vector3, cell: float) -> void:
	var at: Vector2 = view.grid_to_local(Vector2(mark.x, mark.y))
	_warn(mark, StandRestart.VENT_RADIUS, cell)
	var socket: int = restart.socket_at(Vector2(mark.x, mark.y))
	var grip: float = restart.choke[socket] if socket >= 0 else 0.0
	if grip <= 0.0:
		return
	var from: float = -PI * 0.5
	var radius: float = StandRestart.VENT_RADIUS * 0.74 * cell
	draw_arc(at, radius, 0.0, TAU, 40, Color(0, 0, 0, 0.6), maxf(cell * 2.0, 6.0), true)
	draw_arc(at, radius, from, from + TAU * grip, 40, Color.WHITE, maxf(cell * 1.5, 4.5), true)
