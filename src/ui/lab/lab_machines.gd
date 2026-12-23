class_name LabMachines
extends Control
## The instruments that work, two for every dish. They read the run and answer it: the pen
## draws the growth, tubes flare before a flash, mercury falls with the ice, the pump turns
## with the current, the pulse races with the virus and a dead machine drops its switch. Only
## what moves is drawn here; the bodies and the glass around it are LabSolids.

const STEEL: Color = LabProps.STEEL
const TRACE: int = 90
const TICKS_PER_DOT: int = 7
## Redraws per second. Instruments need no more, and simple graphics even less.
const RATE: float = 20.0
const RATE_SIMPLE: float = 8.0
const PEN: Color = Color("0b6b57")
const GRID_INK: Color = Color(0.5, 0.25, 0.2, 0.22)

var dish: int = 0
var sim: DishSim:
	set(value):
		sim = value
		_trace.clear()
		_written = 0
		_beat = 0.0
var bare: bool = false
var dish_at: Vector2 = Vector2(960.0, 540.0)
var dish_radius: float = 480.0

var _time: float = 0.0
var _wait: float = 0.0
var _turn: float = 0.0
var _beat: float = 0.0
var _needle: float = 0.0
var _trace: PackedFloat32Array = PackedFloat32Array()
var _trace_wait: float = 0.0
var _written: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(new_dish: int, at: Vector2, radius: float) -> void:
	dish = new_dish
	dish_at = at
	dish_radius = radius
	queue_redraw()


func _process(delta: float) -> void:
	_wait += delta
	if _wait < 1.0 / (RATE_SIMPLE if Juice.simple_effects else RATE):
		return
	var step: float = minf(_wait, 0.2)
	_wait = 0.0
	if not Juice.reduced_motion:
		_time += step
	_advance(step)
	queue_redraw()


## Moves needles and wheels toward what the run says.
func _advance(step: float) -> void:
	var goal: float = 0.1
	if sim != null:
		goal = _reading()
		var flow: float = sim.hazards.stream.flow if sim.hazards.stream.is_active() else 0.0
		_turn += step * flow * (1.5 + sim.spec.stream * 14.0)
	else:
		_turn += step * 0.6
	_needle = lerpf(_needle, goal, minf(step * 7.0, 1.0))
	_beat = fmod(_beat + step * (0.8 + 1.9 * _needle), 1.0)
	if sim != null:
		_write_growth()
		return
	_trace_wait += step
	if _trace_wait >= 0.12:
		_trace_wait = 0.0
		_trace.append(0.4 + 0.2 * sin(_time * 0.5))
		if _trace.size() > TRACE * 4:
			_trace.remove_at(0)


## The pen moves with the clock of the run, so the curve is the run and nothing else.
func _write_growth() -> void:
	@warning_ignore("integer_division")
	var due: int = sim.ticks / TICKS_PER_DOT
	var from: float = _trace[_trace.size() - 1] if not _trace.is_empty() else 0.0
	var missing: int = due - _written
	for dot: int in missing:
		_trace.append(lerpf(from, sim.grid.coverage(), float(dot + 1) / float(missing)))
	_written = maxi(due, _written)
	if _trace.size() > TRACE * 4:
		_trace = _trace.slice(_trace.size() - TRACE * 4)


## The one number the needle of this dish shows, 0 to 1.
func _reading() -> float:
	var hazards: DishHazards = sim.hazards
	match dish:
		DishDefs.DISH_UV:
			if hazards.chamber.flash_tick >= 0:
				return 0.55 + 0.45 * hazards.chamber.flash_progress(sim.ticks)
			return 0.34 + 0.08 * sin(hazards.chamber.angle * 2.0)
		DishDefs.DISH_COLD:
			var cap: float = float(sim.grid.dish_cells) * FrostField.ICE_CAP_SHARE
			return clampf(float(hazards.frost.ice_cells) / maxf(cap, 1.0) * 1.6, 0.03, 1.0)
		DishDefs.DISH_BLOOD:
			if hazards.virus.mark_tick >= 0:
				return 0.55
			return clampf(0.12 + float(hazards.virus.sick_cells) / 700.0, 0.0, 1.0)
		DishDefs.DISH_LAB:
			return 1.0 if hazards.shifts.current >= 0 else 0.42
	return sim.grid.coverage()


func _draw() -> void:
	var left: Vector2 = LabProps.spot(-1, size, dish_at, dish_radius)
	var right: Vector2 = LabProps.spot(1, size, dish_at, dish_radius)
	match dish:
		DishDefs.DISH_AGAR:
			if not bare:
				_recorder(left)
			_burner(right)
		DishDefs.DISH_UV:
			_tubes()
			_gauge(right)
		DishDefs.DISH_COLD:
			if not bare:
				_thermometer(left)
			_gauge(right)
		DishDefs.DISH_REACTOR:
			if not bare:
				_flask(left)
			_pump(right)
		DishDefs.DISH_BLOOD:
			if not bare:
				_monitor(left)
			_syringes(right)
		DishDefs.DISH_LAB:
			if not bare:
				_beacon(left)
			_fuse_box(right)


## A flat piece with light from above: bright on top, dark at the bottom.
func _slab(box: Rect2, color: Color) -> void:
	draw_rect(Rect2(box.position + Vector2(2.0, 5.0), box.size), Color(0, 0, 0, 0.45))
	var top: Color = color.lightened(0.28)
	var bottom: Color = color.darkened(0.42)
	draw_polygon(
		PackedVector2Array(
			[
				box.position,
				Vector2(box.end.x, box.position.y),
				box.end,
				Vector2(box.position.x, box.end.y)
			]
		),
		PackedColorArray([top, top.darkened(0.1), bottom, bottom.lightened(0.06)])
	)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 3.0)), Color(1, 1, 1, 0.35))
	draw_rect(Rect2(box.position.x, box.end.y - 3.0, box.size.x, 3.0), Color(0, 0, 0, 0.4))


## A chart recorder: the paper runs through and the pen draws how the colony grew.
func _recorder(at: Vector2) -> void:
	var paper: Rect2 = Rect2(at - Vector2(122.0, 65.0), Vector2(244.0, 124.0))
	var shift: float = fmod(_time * 10.0, 28.0)
	for line: int in 10:
		var x: float = paper.end.x - shift - 28.0 * float(line - 1)
		if x > paper.position.x and x < paper.end.x:
			draw_line(Vector2(x, paper.position.y), Vector2(x, paper.end.y), GRID_INK, 1.5)
	for line: int in 4:
		var y: float = lerpf(paper.position.y, paper.end.y, float(line + 1) / 5.0)
		draw_line(Vector2(paper.position.x, y), Vector2(paper.end.x, y), GRID_INK, 1.5)
	var curve: PackedVector2Array = PackedVector2Array()
	var count: int = mini(_trace.size(), TRACE)
	for index: int in count:
		var share: float = _trace[_trace.size() - count + index]
		var x: float = paper.end.x - 24.0 - float(count - 1 - index) * 2.4
		curve.append(Vector2(x, lerpf(paper.end.y - 10.0, paper.position.y + 10.0, share)))
	var pen: Vector2 = Vector2(paper.end.x - 24.0, paper.end.y - 10.0)
	if curve.size() > 1:
		draw_polyline(curve, PEN, 3.5, true)
		pen = curve[curve.size() - 1]
	var foot: Vector2 = Vector2(paper.end.x + 4.0, paper.end.y + 2.0)
	var shade: Vector2 = Vector2(4.0, 8.0)
	SoftBrush.line(self, pen + shade, foot + shade, Color(0, 0, 0, 0.3), 6.0)
	SoftBrush.line(self, pen, foot, LabSolids.BRASS.darkened(0.45), 6.0)
	SoftBrush.line(self, pen - Vector2(1, 2), foot - Vector2(1, 2), LabSolids.BRASS, 2.0)
	SoftBrush.disc(self, pen, 5.0, PEN)


## A spirit burner. Its flame leans in the draught and grows with the colony.
func _burner(at: Vector2) -> void:
	var lean: float = sin(_time * 1.3) * 5.0 + sin(_time * 2.9) * 2.0
	var tall: float = 78.0 + 22.0 * _needle + 3.0 * sin(_time * 2.1)
	for halo: int in 3:
		var reach: float = [210.0, 130.0, 70.0][halo]
		SoftBrush.disc(self, at + Vector2(0.0, -56.0), reach, Color(1.0, 0.62, 0.25, 0.045))
	var foot: Vector2 = at + Vector2(0.0, -32.0)
	for layer: int in 4:
		var share: float = 1.0 - 0.22 * float(layer)
		var tint: Color = [
			Color(1.0, 0.4, 0.1, 0.3),
			Color(1.0, 0.55, 0.16, 0.75),
			Color(1.0, 0.8, 0.4, 0.95),
			Color(1.0, 0.97, 0.85)
		][layer]
		_flame(foot - Vector2(0.0, 5.0 * float(layer)), tall * share, 20.0 * share, lean, tint)
	SoftBrush.disc(self, foot - Vector2(0.0, 5.0), 9.0, Color(0.35, 0.6, 1.0, 0.6))


## A drop with a point on top, bent by the draught.
func _flame(foot: Vector2, tall: float, wide: float, lean: float, tint: Color) -> void:
	var edge: PackedVector2Array = PackedVector2Array()
	for point: int in 22:
		var side: float = -1.0 if point < 11 else 1.0
		var up: float = float(point if point < 11 else 21 - point) / 10.0
		var half: float = wide * sin(PI * pow(up, 0.62)) * (1.0 - 0.35 * up)
		edge.append(foot + Vector2(side * (half + 0.4) + lean * up * up, -tall * up))
	draw_colored_polygon(edge, tint)


## The two tubes of the lamp room. They swell while a flash is on its way.
func _tubes() -> void:
	var power: float = 0.5
	if sim != null:
		power = 0.42 + 0.58 * maxf(_needle - 0.35, 0.0) / 0.65
		if sim.chamber.width <= 0.0:
			power = 0.05
	var violet: Color = Palette.LAMP
	for side: float in [-1.0, 1.0]:
		if bare and side < 0.0:
			continue
		var at: Vector2 = dish_at + Vector2(side * (dish_radius + 74.0), 60.0)
		var half: Vector2 = Vector2(0.0, 284.0)
		for halo: int in 4:
			SoftBrush.line(
				self, at - half, at + half, Color(violet, 0.09 * power), 40.0 + 46.0 * float(halo)
			)
		SoftBrush.line(self, at - half, at + half, violet.darkened(0.3), 26.0)
		SoftBrush.line(self, at - half, at + half, violet.lerp(Color.WHITE, power * 0.7), 15.0)
		SoftBrush.line(self, at - half, at + half, violet.lerp(Color.WHITE, power), 7.0)


## A round gauge with a needle, for lamp current and for the compressor.
func _gauge(at: Vector2) -> void:
	var from: float = PI * 0.8
	var sweep: float = PI * 1.4
	draw_arc(
		at, 62.0, from + sweep * 0.7, from + sweep, 24, Palette.negative().darkened(0.2), 9.0, true
	)
	for tick: int in 15:
		var out: Vector2 = Vector2.RIGHT.rotated(from + sweep * float(tick) / 14.0)
		var width: float = 3.0 if tick % 7 == 0 else 1.8
		SoftBrush.line(self, at + out * 56.0, at + out * 70.0, Color(0.08, 0.08, 0.1), width)
	var hand: Vector2 = Vector2.RIGHT.rotated(from + sweep * clampf(_needle, 0.0, 1.0))
	var shade: Vector2 = Vector2(4.0, 8.0)
	SoftBrush.line(
		self, at + shade - hand * 14.0, at + shade + hand * 60.0, Color(0, 0, 0, 0.3), 6.0
	)
	SoftBrush.line(self, at - hand * 14.0, at + hand * 60.0, Color("7c1216"), 6.0)
	SoftBrush.line(self, at - hand * 12.0 - Vector2(1, 1), at + hand * 58.0, Color("e0484c"), 2.0)
	SoftBrush.disc(self, at + Vector2(2.0, 4.0), 12.0, Color(0, 0, 0, 0.35))
	SoftBrush.disc(self, at, 11.0, STEEL.darkened(0.5))
	SoftBrush.disc(self, at - Vector2(2.0, 3.0), 6.0, STEEL.lightened(0.25))


## The mercury stands high while the dish is free of ice and sinks as it freezes over.
func _thermometer(at: Vector2) -> void:
	var top: Vector2 = at + Vector2(0.0, -100.0)
	var bulb: Vector2 = at + Vector2(0.0, 92.0)
	var level: Vector2 = bulb.lerp(top, 0.92 - 0.8 * _needle)
	var red: Color = Color("ff5a3c").lerp(Color("4aa8ff"), clampf(_needle * 1.4, 0.0, 1.0))
	SoftBrush.line(self, level, bulb, red.darkened(0.4), 14.0)
	SoftBrush.line(self, level - Vector2(2.0, 0.0), bulb - Vector2(2.0, 0.0), red, 7.0)
	SoftBrush.disc(self, bulb, 22.0, red.darkened(0.45))
	SoftBrush.disc(self, bulb - Vector2(3.0, 4.0), 15.0, red)
	SoftBrush.disc(self, bulb - Vector2(6.0, 8.0), 7.0, red.lightened(0.3))
	for tick: int in 9:
		var y: float = lerpf(bulb.y - 40.0, top.y, float(tick) / 8.0)
		var reach: float = 46.0 if tick % 2 == 0 else 36.0
		draw_line(Vector2(at.x + 24.0, y), Vector2(at.x + reach, y), Palette.ICE, 2.5)
	for crystal: int in 9:
		var share: float = float(crystal) / 8.0
		var reach: float = 30.0 * _needle * (0.6 + 0.4 * sin(float(crystal) * 5.0))
		var spot: Vector2 = Vector2(at.x + lerpf(-60.0, 60.0, share), at.y - 132.0)
		SoftBrush.disc(self, spot, reach, Color(Palette.ICE, 0.4))
		SoftBrush.disc(self, spot - Vector2(2.0, 3.0), reach * 0.5, Color(1.0, 1.0, 1.0, 0.4))


## The culture in the flask rises and boils as the colony in the dish does.
func _flask(at: Vector2) -> void:
	var middle: Vector2 = at + Vector2(0.0, 30.0)
	var level: float = lerpf(0.55, -0.55, _needle)
	var from: float = asin(level)
	for depth: int in 3:
		var reach: float = 93.0 - 13.0 * float(depth)
		var broth: PackedVector2Array = PackedVector2Array()
		for step: int in 33:
			var angle: float = lerpf(from, PI - from, float(step) / 32.0)
			broth.append(middle + Vector2(cos(angle), sin(angle)) * reach)
		var lit: Color = Color("7a3f0c").lerp(Color("d8842a"), float(depth) * 0.5)
		draw_colored_polygon(broth, lit)
	var top: float = middle.y + level * 91.0
	var half: float = 91.0 * sqrt(1.0 - level * level)
	# Seen a little from above, the surface is an oval.
	var skin: PackedVector2Array = PackedVector2Array()
	for step: int in 28:
		var angle: float = TAU * float(step) / 28.0
		skin.append(Vector2(middle.x + cos(angle) * half, top + sin(angle) * 11.0))
	draw_colored_polygon(skin, Color("ffc56a"))
	for bubble: int in 12:
		var share: float = fposmod(_time * (0.2 + 0.3 * _needle) + float(bubble) * 0.29, 1.0)
		var x: float = middle.x + sin(float(bubble) * 2.7 + _time * 0.7) * half * 0.6
		var y: float = lerpf(middle.y + 78.0, top, share)
		var reach: float = 3.0 + 5.0 * share
		SoftBrush.disc(self, Vector2(x, y), reach, Color(1.0, 0.85, 0.55, 0.45))
		SoftBrush.disc(
			self, Vector2(x, y) - Vector2.ONE * reach * 0.3, reach * 0.4, Color(1, 1, 1, 0.8)
		)


## The wheel turns the way the current does, and as fast.
func _pump(at: Vector2) -> void:
	for blade: int in 6:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(blade) / 6.0 + _turn)
		var side: Vector2 = out.orthogonal()
		var shape: PackedVector2Array = PackedVector2Array(
			[
				at + out * 18.0 - side * 9.0,
				at + out * 82.0 - side * 4.0,
				at + out * 74.0 + side * 26.0,
				at + out * 18.0 + side * 9.0
			]
		)
		var shade: PackedVector2Array = PackedVector2Array()
		for corner: Vector2 in shape:
			shade.append(corner + Vector2(5.0, 9.0))
		draw_colored_polygon(shade, Color(0, 0, 0, 0.4))
		# Each blade is bent, so one edge of it always looks into the lamp.
		var brass: Color = Color("d99a3e")
		var near: float = 0.5 + 0.5 * side.dot(Vector2(-0.6, -0.8))
		var one: Color = brass.darkened(0.5).lerp(brass.lightened(0.25), near)
		var two: Color = brass.darkened(0.5).lerp(brass.lightened(0.25), 1.0 - near)
		draw_polygon(shape, PackedColorArray([two, two, one, one]))
		draw_line(shape[1], shape[2], brass.lightened(0.4), 2.0, true)


## The pulse of the patient. It quickens while the virus runs.
func _monitor(at: Vector2) -> void:
	var screen: Rect2 = Rect2(at - Vector2(145.0, 76.0), Vector2(290.0, 132.0))
	for line: int in 9:
		var x: float = screen.position.x + screen.size.x * float(line) / 8.0
		draw_line(
			Vector2(x, screen.position.y), Vector2(x, screen.end.y), Color(0.2, 0.5, 0.4, 0.2), 1.0
		)
	var alarm: bool = _needle > 0.4
	var ink: Color = Palette.SICK if alarm else Color("5cffb0")
	var beats: float = 2.0 + 2.0 * _needle
	var wave: PackedVector2Array = PackedVector2Array()
	for step: int in 97:
		var share: float = float(step) / 96.0
		var phase: float = fposmod(share * beats - _beat, 1.0)
		var kick: float = 0.0
		if phase < 0.08:
			kick = -0.16 * sin(phase / 0.08 * PI)
		elif phase < 0.14:
			kick = 0.92 * sin((phase - 0.08) / 0.06 * PI)
		elif phase < 0.2:
			kick = -0.4 * sin((phase - 0.14) / 0.06 * PI)
		elif phase > 0.34 and phase < 0.5:
			kick = 0.2 * sin((phase - 0.34) / 0.16 * PI)
		wave.append(
			Vector2(
				lerpf(screen.position.x, screen.end.x, share),
				lerpf(screen.end.y - 34.0, screen.position.y + 12.0, kick * 0.9)
			)
		)
	draw_polyline(wave, Color(ink, 0.25), 9.0, true)
	draw_polyline(wave, ink, 3.0, true)
	var lamp: Vector2 = at + Vector2(-125.0, 79.0)
	SoftBrush.disc(self, lamp, 7.0, ink.darkened(0.55 - 0.45 * (1.0 - _beat)))
	SoftBrush.disc(self, lamp - Vector2(2.0, 2.0), 2.5, Color(1, 1, 1, 0.7))


## A tray of syringes. The first one empties while its needle is over the dish.
func _syringes(at: Vector2) -> void:
	var used: int = 0
	var draining: float = 0.0
	if sim != null and sim.hazards.virus.is_active():
		used = (sim.hazards.virus.outbreaks + sim.hazards.virus.cures) % 4
		if sim.hazards.virus.mark_tick >= 0:
			draining = sim.hazards.virus.mark_progress(sim.ticks)
	for index: int in 3:
		var fill: float = 1.0
		if index < used:
			fill = 0.06
		elif index == used:
			fill = 1.0 - 0.94 * draining
		_syringe(at + Vector2(-116.0, -56.0 + 56.0 * float(index)), fill)


func _syringe(from: Vector2, fill: float) -> void:
	var to: Vector2 = from + Vector2(150.0, 0.0)
	var plunger: Vector2 = to - Vector2(112.0 * fill, 0.0)
	draw_line(plunger, to, Palette.SICK.darkened(0.5), 22.0)
	draw_line(
		plunger - Vector2(0.0, 2.0), to - Vector2(0.0, 2.0), Palette.SICK.darkened(0.15), 13.0
	)
	draw_line(
		plunger - Vector2(0.0, 5.0), to - Vector2(0.0, 5.0), Palette.SICK.lightened(0.35), 3.0
	)
	draw_line(from - Vector2(18.0, 0.0), plunger, STEEL.darkened(0.45), 9.0)
	draw_line(from - Vector2(18.0, 2.0), plunger - Vector2(0.0, 2.0), STEEL.lightened(0.2), 3.0)
	draw_line(plunger - Vector2(0.0, 11.0), plunger + Vector2(0.0, 11.0), Color("101418"), 8.0)
	var tip: Vector2 = to + Vector2(94.0, 0.0)
	draw_line(to + Vector2(23.0, 5.0), tip + Vector2(3.0, 5.0), Color(0, 0, 0, 0.3), 3.0)
	SoftBrush.line(self, to + Vector2(18.0, 0.0), tip, STEEL.lightened(0.3), 3.0)


## The alarm of the lab. It turns, slowly, in the color of the machine that works.
func _beacon(at: Vector2) -> void:
	var awake: float = smoothstep(0.35, 0.6, _needle)
	var red: Color = Color("ff4a2a")
	if sim != null and sim.hazards.shifts.current >= 0:
		red = HazardLayer.machine_color(sim.hazards.shifts.current)
	SoftBrush.disc(self, at, 130.0, Color(red, 0.07 * awake))
	SoftBrush.disc(self, at, 54.0, red.darkened(0.66 - 0.4 * awake))
	var mirror: Vector2 = Vector2.RIGHT.rotated(_time * 1.1 * signf(awake))
	var side: Vector2 = mirror.orthogonal() * 15.0
	var lit: float = 0.5 + 0.5 * mirror.dot(Vector2(-0.6, -0.8))
	draw_polygon(
		PackedVector2Array([at - mirror * 40.0, at - side, at + mirror * 40.0, at + side]),
		PackedColorArray(
			[
				red.darkened(0.5),
				red.lightened(0.5 * lit),
				Color(1.0, 0.95, 0.85).lerp(red, 0.4 - 0.4 * awake),
				red.darkened(0.3)
			]
		)
	)
	SoftBrush.disc(self, at, 13.0, Color(1.0, 0.92, 0.8, 0.4 + 0.6 * awake))


## One switch for each machine. It drops when its socket in the dish is dead.
func _fuse_box(at: Vector2) -> void:
	for line: int in 3:
		var color: Color = HazardLayer.machine_color(line)
		var dead: bool = false
		if sim != null and line < sim.hazards.lines.count():
			dead = sim.hazards.lines.is_cut(line)
		var middle: Vector2 = Vector2(at.x - 92.0 + 92.0 * float(line), at.y - 14.0)
		var lever: Rect2 = Rect2(
			middle + Vector2(-19.0, 5.0 if dead else -48.0), Vector2(38.0, 43.0)
		)
		_slab(lever, Color("4a4639") if dead else color.darkened(0.25))
		for grip: int in 3:
			var y: float = lever.position.y + 13.0 + 9.0 * float(grip)
			var wide: Vector2 = Vector2(28.0, 0.0)
			var from: Vector2 = Vector2(middle.x - 14.0, y)
			draw_line(from, from + wide, Color(0, 0, 0, 0.4), 3.0)
			draw_line(
				Vector2(middle.x - 14.0, y + 2.5),
				Vector2(middle.x - 14.0, y + 2.5) + wide,
				Color(1, 1, 1, 0.22),
				1.5
			)
		var lamp: Vector2 = middle + Vector2(0.0, 80.0)
		var works: bool = sim == null or sim.hazards.shifts.current == line
		var on: bool = works and not dead
		if on:
			SoftBrush.disc(self, lamp, 28.0, Color(color, 0.2))
		SoftBrush.disc(self, lamp, 11.0, color if on else color.darkened(0.8))
		SoftBrush.disc(self, lamp - Vector2(3.0, 4.0), 4.0, Color(1, 1, 1, 0.9 if on else 0.25))
