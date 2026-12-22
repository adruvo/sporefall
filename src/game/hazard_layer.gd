class_name HazardLayer
extends Control
## What the later dishes add on top of the gel: the turn of the heat coils, swimmers and
## the inlet of the bioreactor, the needle of the blood agar and the power sockets of the
## lab. Reads the sim, never changes it.

const TAIL_POINTS: int = 7
const NEEDLE_LENGTH: float = 34.0
const CABLE_REACH: float = 24.0

var view: DishView

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if view == null or view.sim == null:
		return
	visible = view.sim.spec.dish >= DishDefs.DISH_COLD
	if visible:
		_time += 0.0 if Juice.reduced_motion else delta
		if view.fresh:
			queue_redraw()


func _draw() -> void:
	if view == null or view.sim == null:
		return
	var sim: DishSim = view.sim
	var cell: float = view.cell_size()
	var fade: float = 1.0 - view.takeover
	if fade <= 0.02:
		return
	if (
		sim.hazards.frost.is_cold()
		and sim.hazards.frost.powered
		and sim.phase != DishSim.Phase.ENDED
	):
		_draw_coil_clock(sim, cell)
	if sim.hazards.stream.is_active():
		_draw_inlet(sim, cell)
		_draw_swimmers(sim, cell * fade)
	for line: int in sim.hazards.lines.count():
		_draw_socket(sim, line, cell)
	if sim.phase == DishSim.Phase.RUNNING and sim.hazards.virus.mark_tick >= 0:
		_draw_needle(sim, cell)


## An arc around the warm circle says how long it stays, and before it moves on the next
## coil begins to blink.
func _draw_coil_clock(sim: DishSim, cell: float) -> void:
	var frost: FrostField = sim.hazards.frost
	var warm: int = frost.warm_coil(sim.ticks)
	var left: float = frost.turn_left(sim.ticks)
	var at: Vector2 = view.grid_to_local(Vector2(frost.coil_x[warm], frost.coil_y[warm]))
	var radius: float = frost.radius * cell
	var width: float = maxf(cell * 0.7, 2.5)
	var from: float = -PI * 0.5
	draw_arc(at, radius, from, from + TAU * left, 72, Color(Palette.HEAT, 0.75), width, true)
	if left > 0.3 or sim.spec.coils < 2:
		return
	var next: int = (warm + 1) % sim.spec.coils
	var ahead: Vector2 = view.grid_to_local(Vector2(frost.coil_x[next], frost.coil_y[next]))
	var blink: float = 0.6 if Juice.reduced_motion else 0.45 + 0.35 * sin(_time * 9.0)
	for dash: int in 16:
		var angle: float = TAU * float(dash) / 16.0
		var color: Color = Color(Palette.HEAT, blink)
		draw_arc(ahead, radius, angle, angle + 0.2, 5, color, width, true)


func _draw_inlet(sim: DishSim, cell: float) -> void:
	var angle: float = sim.hazards.stream.inlet
	var out: Vector2 = Vector2.RIGHT.rotated(angle)
	var middle: Vector2 = view.grid_to_local(Vector2(DishGrid.CENTER, DishGrid.CENTER))
	var mouth: Vector2 = middle + out * cell * 84.0
	var back: Vector2 = middle + out * cell * 97.0
	var glass: Color = Palette.glass(sim.spec.dish)
	SoftBrush.line(
		self, mouth + Vector2(2, 4), back + Vector2(2, 4), Color(0, 0, 0, 0.4), cell * 6.0
	)
	SoftBrush.line(self, mouth, back, glass.darkened(0.7), cell * 5.6)
	SoftBrush.line(self, mouth, back, glass.darkened(0.35), cell * 3.6)
	draw_line(
		mouth - out.orthogonal() * cell,
		back - out.orthogonal() * cell,
		Color(1, 1, 1, 0.45),
		cell * 0.6
	)
	SoftBrush.disc(self, mouth, cell * 2.6, glass.darkened(0.6))
	SoftBrush.disc(self, mouth, cell * 1.6, Color(0.0, 0.03, 0.04))


## Rod shaped bacteria with a tail that beats faster while they eat.
func _draw_swimmers(sim: DishSim, cell: float) -> void:
	var stream: StreamField = sim.hazards.stream
	var color: Color = Palette.rival()
	for index: int in stream.swimmer_back.size():
		if stream.swimmer_back[index] != 0:
			continue
		var spot: Vector2 = Vector2(stream.swimmer_x[index], stream.swimmer_y[index])
		var at: Vector2 = view.grid_to_local(spot)
		var eats: bool = sim.grid.count_kind_in_circle(spot.x, spot.y, 4.0, DishGrid.MYCELIUM) > 6
		var dir: Vector2 = Vector2.RIGHT.rotated(stream.swimmer_dir[index])
		var side: Vector2 = dir.orthogonal()
		var beat: float = _time * (17.0 if eats else 10.0) + float(index) * 2.0
		var tail: PackedVector2Array = PackedVector2Array()
		for point: int in TAIL_POINTS:
			var share: float = float(point) / float(TAIL_POINTS - 1)
			var wave: float = sin(beat - share * 7.0) * share * cell * 1.6
			tail.append(at - dir * cell * (2.0 + share * 6.5) + side * wave)
		draw_polyline(tail, color.lightened(0.2), maxf(cell * 0.45, 1.5), true)
		var head: Vector2 = at + dir * cell * 1.9
		var rear: Vector2 = at - dir * cell * 1.9
		_capsule(
			rear + Vector2(1.5, 3.0), head + Vector2(1.5, 3.0), cell * 2.2, Color(0, 0, 0, 0.35)
		)
		_capsule(rear, head, cell * 2.2, Color(0.2, 0.0, 0.12))
		_capsule(rear, head, cell * 1.75, color)
		var light: Vector2 = -Vector2(0.5, 0.7) * cell * 0.7
		_capsule(rear + light, head + light, cell * 0.5, color.lightened(0.6))
		if eats:
			draw_arc(at, cell * 5.4, beat * 0.2, beat * 0.2 + 4.4, 20, Color(color, 0.8), 2.5, true)


func _capsule(from: Vector2, to: Vector2, radius: float, color: Color) -> void:
	draw_line(from, to, color, radius * 2.0)
	SoftBrush.disc(self, from, radius, color)
	SoftBrush.disc(self, to, radius, color)


## The injector swings in from the rim and its tip goes down on the marked spot.
func _draw_needle(sim: DishSim, cell: float) -> void:
	var virus: VirusFront = sim.hazards.virus
	var at: Vector2 = view.grid_to_local(virus.mark_at)
	var share: float = virus.mark_progress(sim.ticks)
	ChamberLayer.draw_warning(self, at, cell * 7.0, share, cell)
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var away: Vector2 = (virus.mark_at - middle).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	away = away.lerp(Vector2(0.6, -0.8), 0.5).normalized()
	var ease_in: float = share * share
	var tip: Vector2 = at + away * cell * lerpf(20.0, 0.0, ease_in)
	var steel: Color = Color("cfdde2")
	var hub: Vector2 = tip + away * cell * NEEDLE_LENGTH * 0.45
	var end: Vector2 = tip + away * cell * NEEDLE_LENGTH
	var drop: Vector2 = Vector2(cell * 2.0, cell * 3.0) * (1.2 - ease_in)
	SoftBrush.line(self, tip + drop, end + drop, Color(0, 0, 0, 0.3), cell * 3.0)
	SoftBrush.line(self, tip, hub, steel.darkened(0.3), maxf(cell * 0.8, 2.0))
	SoftBrush.line(self, tip, hub, steel, maxf(cell * 0.3, 1.0))
	SoftBrush.line(self, hub, end, steel.darkened(0.65), cell * 5.4)
	SoftBrush.line(self, hub, end, Palette.SICK.darkened(0.35), cell * 3.6)
	var shine: Vector2 = away.orthogonal() * cell * 1.1
	SoftBrush.line(self, hub + shine, end + shine, Color(1, 1, 1, 0.5), cell * 0.6)
	SoftBrush.line(self, hub - shine * 3.2, hub + shine * 3.2, steel, cell * 1.0)


## A plug at the rim with the sign of its machine. Growth eats through it, then it is dead.
func _draw_socket(sim: DishSim, line: int, cell: float) -> void:
	var lines: PowerLines = sim.hazards.lines
	var spot: Vector2 = lines.socket(line)
	var at: Vector2 = view.grid_to_local(spot)
	var out: Vector2 = (spot - Vector2(DishGrid.CENTER, DishGrid.CENTER)).normalized()
	var dead: bool = lines.is_cut(line)
	var color: Color = machine_color(line)
	var ink: Color = color.darkened(0.7).lerp(Color(0.12, 0.12, 0.13), 0.5 if dead else 0.0)
	var works: bool = sim.hazards.shifts.current == line
	var wakes: bool = sim.hazards.shifts.coming == line and sim.phase == DishSim.Phase.RUNNING
	var blink: float = 0.5 if Juice.reduced_motion else 0.5 + 0.5 * sin(_time * 10.0)
	# One machine is awake, the others are only there.
	if not dead and not works:
		color = color.darkened(0.5 - (0.5 * blink if wakes else 0.0))
	var cable: Color = Color("2b2f35") if dead else color.darkened(0.45)
	var end: Vector2 = at + out * cell * CABLE_REACH
	SoftBrush.line(self, at + Vector2(2, 5), end + Vector2(2, 5), Color(0, 0, 0, 0.4), cell * 3.6)
	SoftBrush.line(self, at, end, cable.darkened(0.4), cell * 3.4)
	SoftBrush.line(self, at, end, cable, cell * 1.8)
	if works and not Juice.reduced_motion:
		var run: float = fmod(_time * 0.9 + float(line) * 0.3, 1.0)
		SoftBrush.disc(self, end.lerp(at, run), cell * 1.0, color.lightened(0.5))
	var radius: float = PowerLines.RADIUS * cell * (1.35 if works else 1.0)
	if works or wakes:
		var halo: float = radius * (1.5 + 0.25 * blink)
		SoftBrush.disc(self, at, halo, Color(color, 0.3))
	SoftBrush.disc(self, at + Vector2(1.5, 4.0), radius, Color(0, 0, 0, 0.4))
	SoftBrush.disc(self, at, radius, ink)
	draw_arc(at, radius, 0.0, TAU, 40, cable, maxf(cell * 0.8, 2.5), true)
	_machine_sign(at, line, radius * 0.5, Color(0.45, 0.47, 0.5) if dead else color.lightened(0.3))
	if dead:
		SoftBrush.line(self, at - out * radius, at + out * radius, Color(0, 0, 0, 0.8), cell * 1.4)
		return
	var eaten: float = lines.eaten[line]
	if eaten > 0.0:
		var arc: float = -PI * 0.5 + TAU * eaten
		draw_arc(at, radius * 1.25, -PI * 0.5, arc, 40, Color.WHITE, maxf(cell * 1.1, 3.5), true)


static func machine_color(line: int) -> Color:
	match line:
		PowerLines.Machine.LAMP:
			return Palette.LAMP.lightened(0.25)
		PowerLines.Machine.COOLING:
			return Palette.ICE
	return Palette.SICK


func _machine_sign(at: Vector2, line: int, radius: float, color: Color) -> void:
	var width: float = maxf(radius * 0.22, 2.0)
	match line:
		PowerLines.Machine.LAMP:
			SoftBrush.disc(self, at, radius * 0.4, color)
			for ray: int in 8:
				var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(ray) / 8.0)
				SoftBrush.line(self, at + out * radius * 0.62, at + out * radius, color, width)
		PowerLines.Machine.COOLING:
			for arm: int in 6:
				var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 6.0)
				var twig: Vector2 = out.orthogonal() * radius * 0.25
				SoftBrush.line(self, at, at + out * radius, color, width)
				SoftBrush.line(
					self, at + out * radius * 0.6 + twig, at + out * radius * 0.4, color, width
				)
				SoftBrush.line(
					self, at + out * radius * 0.6 - twig, at + out * radius * 0.4, color, width
				)
		_:
			var down: Vector2 = Vector2(-0.7, 0.7)
			SoftBrush.line(self, at + down * radius, at - down * radius * 0.1, color, width * 0.7)
			SoftBrush.line(self, at - down * radius * 0.1, at - down * radius, color, width * 2.6)
