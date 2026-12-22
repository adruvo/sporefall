class_name LabMachines
extends Control
## The instruments that work, two for every dish. They read the run and answer it: the pen
## draws the growth, tubes flare before a flash, mercury falls with the ice, the pump turns
## with the current, the pulse races with the virus and a dead machine drops its switch.

const STEEL: Color = LabProps.STEEL
const TRACE: int = 90
const TICKS_PER_DOT: int = 7
## Redraws per second. Instruments need no more, and simple graphics even less.
const RATE: float = 20.0
const RATE_SIMPLE: float = 8.0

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
			_gauge(right, Palette.LAMP.lightened(0.35), Color("1b1630"))
		DishDefs.DISH_COLD:
			if not bare:
				_thermometer(left)
			_gauge(right, Palette.ICE, Color("22323e"))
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


func _case(box: Rect2, color: Color, corner: float) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(corner))
	style.border_color = color.lightened(0.22)
	style.border_width_top = 3
	style.border_width_left = 2
	style.shadow_color = LabProps.SHADOW
	style.shadow_size = 16
	style.shadow_offset = LabProps.DROP
	draw_style_box(style, box)
	for corner_at: Vector2 in [
		box.position + Vector2(14.0, 14.0),
		box.position + Vector2(box.size.x - 14.0, 14.0),
		box.end - Vector2(14.0, 14.0),
		box.position + Vector2(14.0, box.size.y - 14.0)
	]:
		SoftBrush.disc(self, corner_at, 5.0, STEEL.darkened(0.5))


## A chart recorder: the paper runs through and the pen draws how the colony grew.
func _recorder(at: Vector2) -> void:
	var box: Rect2 = Rect2(at - Vector2(165.0, 92.0), Vector2(330.0, 184.0))
	_case(box, Color("4a2f1c"), 14.0)
	var paper: Rect2 = box.grow_individual(-24.0, -24.0, -24.0, -30.0)
	draw_rect(paper, Color("b9ad8e"))
	var shift: float = fmod(_time * 10.0, 28.0)
	for line: int in 11:
		var x: float = paper.end.x - shift - 28.0 * float(line - 1)
		if x > paper.position.x and x < paper.end.x:
			draw_line(
				Vector2(x, paper.position.y),
				Vector2(x, paper.end.y),
				Color(0.5, 0.25, 0.2, 0.22),
				1.5
			)
	for line: int in 4:
		var y: float = lerpf(paper.position.y, paper.end.y, float(line + 1) / 5.0)
		draw_line(
			Vector2(paper.position.x, y), Vector2(paper.end.x, y), Color(0.5, 0.25, 0.2, 0.22), 1.5
		)
	var curve: PackedVector2Array = PackedVector2Array()
	var count: int = mini(_trace.size(), TRACE)
	for index: int in count:
		var share: float = _trace[_trace.size() - count + index]
		var x: float = paper.end.x - 34.0 - float(count - 1 - index) * 2.7
		curve.append(Vector2(x, lerpf(paper.end.y - 10.0, paper.position.y + 10.0, share)))
	var pen: Vector2 = Vector2(paper.end.x - 34.0, paper.end.y - 10.0)
	if curve.size() > 1:
		draw_polyline(curve, Color("0b6b57"), 3.5, true)
		pen = curve[curve.size() - 1]
	SoftBrush.line(self, pen, Vector2(paper.end.x + 8.0, box.end.y - 14.0), Color("20160e"), 5.0)
	SoftBrush.disc(self, pen, 5.0, Color("0b6b57"))


## A spirit burner. Its flame leans away from whatever just happened in the dish.
func _burner(at: Vector2) -> void:
	var lean: float = sin(_time * 2.3) * 5.0 + sin(_time * 7.1) * 2.0
	var tall: float = 74.0 + 22.0 * _needle + 5.0 * sin(_time * 11.0)
	SoftBrush.disc(self, at + Vector2(0.0, -40.0), 190.0, Color(1.0, 0.62, 0.25, 0.05))
	SoftBrush.disc(self, at + Vector2(0.0, -40.0), 120.0, Color(1.0, 0.62, 0.25, 0.07))
	SoftBrush.disc(self, at + Vector2(10.0, 60.0), 66.0, LabProps.SHADOW)
	SoftBrush.disc(self, at + Vector2(0.0, 42.0), 62.0, Color("1d3a44"))
	SoftBrush.disc(self, at + Vector2(0.0, 48.0), 50.0, Color("3f7f92").darkened(0.35))
	draw_arc(
		at + Vector2(0.0, 42.0), 54.0, PI * 1.05, PI * 1.45, 20, Color(1, 1, 1, 0.5), 5.0, true
	)
	draw_rect(Rect2(at + Vector2(-19.0, -34.0), Vector2(38.0, 26.0)), Color("8a6a34"))
	draw_rect(Rect2(at + Vector2(-19.0, -34.0), Vector2(9.0, 26.0)), Color("d8b46a"))
	for layer: int in 3:
		var share: float = 1.0 - 0.3 * float(layer)
		var wide: float = 20.0 * share
		var foot: Vector2 = at + Vector2(0.0, -34.0)
		var tip: Vector2 = foot + Vector2(lean, -tall * share)
		var flame: PackedVector2Array = PackedVector2Array(
			[
				foot + Vector2(-wide * 0.5, 0.0),
				foot + Vector2(-wide, -tall * share * 0.3),
				foot + Vector2(-wide * 0.55 + lean * 0.5, -tall * share * 0.65),
				tip,
				foot + Vector2(wide * 0.55 + lean * 0.5, -tall * share * 0.65),
				foot + Vector2(wide, -tall * share * 0.3),
				foot + Vector2(wide * 0.5, 0.0)
			]
		)
		var tint: Color = [
			Color(1.0, 0.45, 0.12, 0.8), Color(1.0, 0.75, 0.3), Color(0.75, 0.9, 1.0)
		][layer]
		draw_colored_polygon(flame, tint)


## The two tubes of the lamp room. They swell while a flash is on its way.
func _tubes() -> void:
	var power: float = 0.5
	if sim != null:
		power = 0.42 + 0.58 * maxf(_needle - 0.35, 0.0) / 0.65
		if sim.chamber.width <= 0.0:
			power = 0.05
	var flicker: float = 1.0 - 0.06 * absf(sin(_time * 23.0)) * power
	var violet: Color = Palette.LAMP
	for side: float in [-1.0, 1.0]:
		if bare and side < 0.0:
			continue
		var at: Vector2 = dish_at + Vector2(side * (dish_radius + 74.0), 60.0)
		var half: Vector2 = Vector2(0.0, 300.0)
		_case(
			Rect2(at - half - Vector2(32.0, 44.0), half * 2.0 + Vector2(64.0, 88.0)),
			Color("1a1530"),
			18.0
		)
		for halo: int in 4:
			SoftBrush.line(
				self, at - half, at + half, Color(violet, 0.09 * power), 40.0 + 46.0 * float(halo)
			)
		SoftBrush.line(self, at - half, at + half, violet.darkened(0.25), 24.0)
		SoftBrush.line(self, at - half, at + half, violet.lerp(Color.WHITE, power * flicker), 11.0)


## A round gauge with a needle, for lamp current and for the compressor.
func _gauge(at: Vector2, color: Color, body: Color) -> void:
	_case(Rect2(at - Vector2(112.0, 104.0), Vector2(224.0, 208.0)), body, 18.0)
	SoftBrush.disc(self, at, 84.0, body.darkened(0.6))
	SoftBrush.disc(self, at, 76.0, Color("d9d5c4").darkened(0.42))
	var from: float = PI * 0.8
	var sweep: float = PI * 1.4
	draw_arc(
		at, 62.0, from + sweep * 0.7, from + sweep, 24, Palette.negative().darkened(0.1), 9.0, true
	)
	for tick: int in 15:
		var out: Vector2 = Vector2.RIGHT.rotated(from + sweep * float(tick) / 14.0)
		SoftBrush.line(
			self,
			at + out * 56.0,
			at + out * 70.0,
			Color(0.08, 0.08, 0.1),
			3.0 if tick % 7 == 0 else 1.8
		)
	var shake: float = 0.02 * sin(_time * 31.0) * _needle
	var hand: Vector2 = Vector2.RIGHT.rotated(from + sweep * clampf(_needle + shake, 0.0, 1.0))
	SoftBrush.line(
		self,
		at + Vector2(3, 5) - hand * 12.0,
		at + Vector2(3, 5) + hand * 60.0,
		Color(0, 0, 0, 0.35),
		6.0
	)
	SoftBrush.line(self, at - hand * 14.0, at + hand * 60.0, Color("a81e22"), 5.0)
	SoftBrush.disc(self, at, 10.0, body.lightened(0.15))
	draw_arc(at, 80.0, 0.0, TAU, 60, color.darkened(0.3), 7.0, true)
	draw_arc(at, 80.0, PI * 1.05, PI * 1.55, 24, Color(1.0, 1.0, 1.0, 0.6), 3.0, true)


## The mercury stands high while the dish is free of ice and sinks as it freezes over.
func _thermometer(at: Vector2) -> void:
	var box: Rect2 = Rect2(at - Vector2(56.0, 128.0), Vector2(112.0, 256.0))
	_case(box, Color("2f4a5a"), 16.0)
	var top: Vector2 = at + Vector2(0.0, -100.0)
	var bulb: Vector2 = at + Vector2(0.0, 92.0)
	SoftBrush.line(self, top, bulb, Color("0a141a"), 24.0)
	SoftBrush.disc(self, bulb, 24.0, Color("0a141a"))
	var level: Vector2 = bulb.lerp(top, 0.92 - 0.8 * _needle)
	var red: Color = Color("ff5a3c").lerp(Color("4aa8ff"), clampf(_needle * 1.4, 0.0, 1.0))
	SoftBrush.line(self, level, bulb, red, 12.0)
	SoftBrush.disc(self, bulb, 18.0, red)
	SoftBrush.disc(self, bulb - Vector2(6.0, 7.0), 5.0, Color(1, 1, 1, 0.7))
	for tick: int in 9:
		var y: float = lerpf(bulb.y - 34.0, top.y, float(tick) / 8.0)
		draw_line(
			Vector2(at.x + 20.0, y),
			Vector2(at.x + (42.0 if tick % 2 == 0 else 32.0), y),
			Palette.ICE,
			2.5
		)
	SoftBrush.line(
		self, top - Vector2(7.0, 0.0), bulb - Vector2(7.0, 20.0), Color(1.0, 1.0, 1.0, 0.4), 3.0
	)
	for crystal: int in 7:
		var share: float = float(crystal) / 6.0
		var reach: float = 26.0 * _needle * (0.6 + 0.4 * sin(float(crystal) * 5.0))
		draw_circle(
			Vector2(lerpf(box.position.x, box.end.x, share), box.position.y),
			reach,
			Color(Palette.ICE, 0.5),
			true
		)


## The culture in the flask rises and boils as the colony in the dish does.
func _flask(at: Vector2) -> void:
	var glass: Color = Palette.glass(dish)
	SoftBrush.disc(self, at + LabProps.DROP + Vector2(0.0, 30.0), 100.0, LabProps.SHADOW)
	draw_rect(
		Rect2(at + Vector2(-24.0, -128.0), Vector2(48.0, 90.0)), Color(glass.darkened(0.7), 0.9)
	)
	SoftBrush.disc(self, at + Vector2(0.0, 30.0), 100.0, Color(glass.darkened(0.75), 0.95))
	var level: float = lerpf(0.55, -0.55, _needle)
	var broth: PackedVector2Array = PackedVector2Array()
	var middle: Vector2 = at + Vector2(0.0, 30.0)
	var from: float = asin(level)
	for step: int in 33:
		var angle: float = lerpf(from, PI - from, float(step) / 32.0)
		broth.append(middle + Vector2(cos(angle), sin(angle)) * 91.0)
	draw_colored_polygon(broth, Color("c8741c").darkened(0.2))
	var top: float = middle.y + level * 91.0
	var half: float = 91.0 * sqrt(1.0 - level * level)
	SoftBrush.line(
		self, Vector2(middle.x - half, top), Vector2(middle.x + half, top), Color("ffcf7a"), 6.0
	)
	for bubble: int in 12:
		var share: float = fposmod(_time * (0.25 + 0.5 * _needle) + float(bubble) * 0.29, 1.0)
		var x: float = middle.x + sin(float(bubble) * 2.7 + _time) * half * 0.6
		var y: float = lerpf(middle.y + 78.0, top, share)
		SoftBrush.disc(self, Vector2(x, y), 3.0 + 5.0 * share, Color(1.0, 0.9, 0.65, 0.65))
	draw_arc(middle, 96.0, 0.0, TAU, 64, glass.darkened(0.15), 5.0, true)
	draw_arc(middle, 78.0, PI * 1.05, PI * 1.45, 20, Color(1, 1, 1, 0.45), 7.0, true)
	SoftBrush.line(self, at + Vector2(-30.0, -128.0), at + Vector2(30.0, -128.0), glass, 7.0)


## The wheel turns the way the current does, and as fast.
func _pump(at: Vector2) -> void:
	SoftBrush.disc(self, at + LabProps.DROP, 112.0, LabProps.SHADOW)
	SoftBrush.disc(self, at, 110.0, Color("5e3a14"))
	SoftBrush.disc(self, at, 92.0, Color("1c1008"))
	for blade: int in 6:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(blade) / 6.0 + _turn)
		var side: Vector2 = out.orthogonal()
		draw_colored_polygon(
			PackedVector2Array(
				[
					at + out * 18.0 - side * 9.0,
					at + out * 82.0 - side * 4.0,
					at + out * 74.0 + side * 26.0,
					at + out * 18.0 + side * 9.0
				]
			),
			Color("d99a3e").darkened(0.12 + 0.2 * absf(out.y))
		)
	SoftBrush.disc(self, at, 24.0, Color("f0c070").darkened(0.2))
	SoftBrush.disc(self, at, 11.0, Color("3a240c"))
	draw_arc(at, 101.0, 0.0, TAU, 72, Color("b07628"), 14.0, true)
	for bolt: int in 8:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(bolt) / 8.0 + 0.2)
		SoftBrush.disc(self, at + out * 101.0, 6.0, Color("3a240c"))
	draw_arc(at, 106.0, PI * 1.05, PI * 1.6, 30, Color(1.0, 0.92, 0.75, 0.6), 4.0, true)


## The pulse of the patient. It races while the virus runs.
func _monitor(at: Vector2) -> void:
	var box: Rect2 = Rect2(at - Vector2(165.0, 96.0), Vector2(330.0, 192.0))
	_case(box, Color("3a3f45"), 20.0)
	var screen: Rect2 = box.grow_individual(-20.0, -20.0, -20.0, -40.0)
	draw_rect(screen, Color("05100c"))
	for line: int in 9:
		var x: float = screen.position.x + screen.size.x * float(line) / 8.0
		draw_line(
			Vector2(x, screen.position.y), Vector2(x, screen.end.y), Color(0.2, 0.5, 0.4, 0.2), 1.0
		)
	var alarm: bool = _needle > 0.4
	var ink: Color = Palette.SICK if alarm else Color("5cffb0")
	var beats: float = 2.0 + 3.0 * _needle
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
	var lit: float = 1.0 if _beat < 0.16 else 0.25
	SoftBrush.disc(self, Vector2(box.position.x + 40.0, box.end.y - 20.0), 8.0, Color(ink, lit))
	for knob: int in 3:
		draw_circle(
			Vector2(box.end.x - 40.0 - 34.0 * float(knob), box.end.y - 20.0),
			10.0,
			Color("15181b"),
			true
		)


## A tray of syringes. The first one empties while its needle is over the dish.
func _syringes(at: Vector2) -> void:
	var tray: Rect2 = Rect2(at - Vector2(160.0, 104.0), Vector2(320.0, 208.0))
	_case(tray, Color("565e64"), 18.0)
	draw_rect(tray.grow(-16.0), Color("23282c"))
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
		_syringe(tray.position + Vector2(44.0, 48.0 + 56.0 * float(index)), fill)


func _syringe(from: Vector2, fill: float) -> void:
	var to: Vector2 = from + Vector2(150.0, 0.0)
	draw_line(from + Vector2(4.0, 7.0), to + Vector2(4.0, 7.0), LabProps.SHADOW, 28.0)
	draw_line(from, to, Color("8f9aa0").darkened(0.45), 28.0)
	var plunger: Vector2 = to - Vector2(112.0 * fill, 0.0)
	draw_line(plunger, to, Palette.SICK.darkened(0.12), 19.0)
	draw_line(plunger, to, Palette.SICK.lightened(0.3), 4.0)
	draw_line(from - Vector2(20.0, 0.0), plunger, STEEL, 7.0)
	draw_line(plunger - Vector2(0.0, 11.0), plunger + Vector2(0.0, 11.0), Color("101418"), 7.0)
	SoftBrush.line(self, to, to + Vector2(76.0, 0.0), STEEL.lightened(0.3), 3.0)
	draw_line(from - Vector2(20.0, 15.0), from + Vector2(-20.0, 15.0), STEEL, 7.0)
	draw_line(from - Vector2(0.0, 8.0), to - Vector2(0.0, 8.0), Color(1.0, 1.0, 1.0, 0.45), 3.0)


## The alarm of the lab. It turns in the color of the machine that works.
func _beacon(at: Vector2) -> void:
	var awake: float = smoothstep(0.35, 0.6, _needle)
	var red: Color = Color("ff4a2a")
	if sim != null and sim.hazards.shifts.current >= 0:
		red = HazardLayer.machine_color(sim.hazards.shifts.current)
	if awake > 0.02:
		for side: int in 2:
			var angle: float = _time * 3.2 + PI * float(side)
			var beam: PackedVector2Array = PackedVector2Array([at])
			for step: int in 7:
				var out: Vector2 = Vector2.RIGHT.rotated(angle - 0.32 + 0.64 * float(step) / 6.0)
				beam.append(at + out * 250.0)
			draw_colored_polygon(beam, Color(red, 0.13 * awake))
	SoftBrush.disc(self, at + LabProps.DROP, 78.0, LabProps.SHADOW)
	SoftBrush.disc(self, at, 76.0, Color("3c3a30"))
	SoftBrush.disc(self, at, 58.0, Color("2a0a06"))
	SoftBrush.disc(self, at, 52.0, red.darkened(0.62 - 0.5 * awake))
	var mirror: Vector2 = Vector2.RIGHT.rotated(_time * 3.2 * signf(awake))
	SoftBrush.line(
		self, at - mirror * 42.0, at + mirror * 42.0, Color(1.0, 0.85, 0.7, 0.35 + 0.6 * awake), 9.0
	)
	SoftBrush.disc(self, at, 14.0, Color(1.0, 0.92, 0.8, 0.4 + 0.6 * awake))
	draw_arc(at, 58.0, PI * 1.05, PI * 1.5, 20, Color(1.0, 1.0, 1.0, 0.5), 5.0, true)
	for bolt: int in 6:
		draw_circle(
			at + Vector2.RIGHT.rotated(TAU * float(bolt) / 6.0) * 68.0, 5.0, Color("14130f"), true
		)


## One switch for each machine. It drops when its socket in the dish is dead.
func _fuse_box(at: Vector2) -> void:
	var box: Rect2 = Rect2(at - Vector2(155.0, 100.0), Vector2(310.0, 200.0))
	_case(box, Color("4a4632"), 14.0)
	for line: int in 3:
		var color: Color = HazardLayer.machine_color(line)
		var dead: bool = false
		if sim != null and line < sim.hazards.lines.count():
			dead = sim.hazards.lines.is_cut(line)
		var middle: Vector2 = Vector2(at.x - 92.0 + 92.0 * float(line), at.y - 14.0)
		draw_rect(Rect2(middle - Vector2(26.0, 54.0), Vector2(52.0, 108.0)), Color("0c0c0a"))
		var lever: Vector2 = middle + Vector2(-20.0, 4.0 if dead else -48.0)
		draw_rect(
			Rect2(lever, Vector2(40.0, 44.0)), Color("35332a") if dead else color.darkened(0.2)
		)
		draw_rect(Rect2(lever, Vector2(40.0, 8.0)), Color(1, 1, 1, 0.12 if dead else 0.45))
		var lamp: Vector2 = middle + Vector2(0.0, 80.0)
		var works: bool = sim == null or sim.hazards.shifts.current == line
		if not dead and works:
			SoftBrush.disc(self, lamp, 24.0, Color(color, 0.22))
		SoftBrush.disc(
			self, lamp, 11.0, color.lightened(0.3) if works and not dead else Color("1a1916")
		)
		if dead and not Juice.reduced_motion and fmod(_time + float(line), 1.7) < 0.12:
			for spark: int in 5:
				var out: Vector2 = Vector2.RIGHT.rotated(float(spark) * 1.4 + _time)
				SoftBrush.line(self, middle, middle + out * 34.0, Color(1.0, 0.95, 0.7), 2.5)
