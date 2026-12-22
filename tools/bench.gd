extends Node
## Performance bench of the real hot path: a fully mutated colony on the hardest tier of
## a dish, played by the bot, stepped at the sim rate and drawn with the bench, the dish and
## the readouts around it, vsync off. Prints frame times and the cost of one sim step.
##
## Run: tools\bench.cmd 900          (or: godot --path . -- --bench=900)
##      tools\bench.cmd 900uv        the same for dish 2 with two lamps
##      tools\bench.cmd 900d5        any dish from d1 to d6
##      tools\bench.cmd 900d5low     with simple graphics
##      ... -- --bench=900d5 --without=hud      the difference is what that part costs:
##                                   hud, bench, surface, overlay, layers or bot
## Works with --headless too (then only script time is measured, nothing is drawn).

const WARMUP_FRAMES: int = 60

## Measured frame count from --bench=N.
var argument: String = "900"

var _sim: DishSim
var _bot: BotPlayer
var _view: DishView
var _hud: GameHud
var _backdrop: Backdrop
var _dish: int = 0
var _fx: RunFx
var _ticker: FixedTick = FixedTick.new(DishSim.TICKS_PER_SECOND)
var _measured: int = 900
var _frame: int = 0
var _runs: int = 0
var _with_bot: bool = true
## The dish can fall, so the last stand is in the picture.
var _with_stand: bool = false
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _step_usec: PackedInt64Array = PackedInt64Array()
var _last_usec: int = 0
var _peak_tips: int = 0
var _gpu_ms: float = 0.0


func _ready() -> void:
	# to_int() reads every digit in a text: "900d5" would be 9005.
	var digits: int = 0
	while digits < argument.length() and argument[digits].is_valid_int():
		digits += 1
	_measured = maxi(argument.left(digits).to_int(), 60)
	# The boot screen hands over to the menu first, or the menu would run below the bench.
	while get_tree().current_scene == null or get_tree().current_scene is BootScreen:
		await get_tree().process_frame
	var scene: Node = get_tree().current_scene
	if scene is CanvasItem:
		var canvas: CanvasItem = scene
		canvas.visible = false
	if scene != null:
		scene.process_mode = Node.PROCESS_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var tail: String = argument.substr(digits)
	Juice.simple_effects = tail.ends_with("low")
	tail = tail.trim_suffix("low")
	_with_stand = tail.ends_with("stand")
	tail = tail.trim_suffix("stand")
	_dish = DishDefs.DISH_UV if tail == "uv" else maxi(tail.trim_prefix("d").to_int() - 1, 0)
	_backdrop = Backdrop.new()
	_view = DishView.new()
	_hud = GameHud.new()
	for layer: Control in [_backdrop, _view, _hud]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
	_view.offset_top = 26.0
	_view.offset_bottom = -26.0
	_backdrop.dish = _dish
	_hud.set_run_info(_dish, 1, 0.5, true)
	_hud.set_ready_mode(false)
	_fx = RunFx.new(_view.overlay, ScreenShake.new(), get_tree())
	_start_run()
	_leave_out(DevTools.argument(OS.get_cmdline_user_args(), "--without"))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last_usec = Time.get_ticks_usec()


## Switches parts of the picture off, to measure each of them alone.
func _leave_out(parts: String) -> void:
	_with_bot = not parts.contains("bot")
	var out: Array[Control] = []
	if parts.contains("hud"):
		out.append(_hud)
	if parts.contains("bench"):
		out.append(_backdrop)
	for child: Node in _view.get_children():
		if not child is Control:
			continue
		var layer: Control = child
		var name_of: String = "layers"
		if layer is ColorRect:
			name_of = "surface"
		elif layer is DishOverlay:
			name_of = "overlay"
		if parts.contains(name_of):
			out.append(layer)
	for layer: Control in out:
		layer.hide()
		layer.process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if _sim == null:
		return
	if _sim.phase == DishSim.Phase.READY:
		_bot.act(_sim)
	for tick: int in _ticker.advance(minf(delta, 0.1)):
		# Once per tick like everywhere else: the hand of a player costs no frame time.
		if _with_bot:
			_bot.act(_sim)
		var before: int = Time.get_ticks_usec()
		_sim.step()
		if _frame > WARMUP_FRAMES:
			_step_usec.append(Time.get_ticks_usec() - before)
	_fx.consume(_sim)
	_hud.refresh(_sim, 1000)
	_backdrop.glow = _sim.grid.coverage()
	_peak_tips = maxi(_peak_tips, _sim.tip_count)
	if _sim.phase == DishSim.Phase.ENDED:
		_start_run()
	var now: int = Time.get_ticks_usec()
	_frame += 1
	if _frame > WARMUP_FRAMES:
		_frame_usec.append(now - _last_usec)
		var screen: RID = get_viewport().get_viewport_rid()
		_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(screen)
	_last_usec = now
	if _frame >= WARMUP_FRAMES + _measured:
		_report()
		get_tree().quit(0)


func _start_run() -> void:
	var levels: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		if not (def.is_fork() and levels.has(def.other_side)):
			levels[def.id] = def.max_level
	var spec: DishSpec = DishDefs.spec(_dish, DishDefs.MAX_TIER)
	# The goal is out of reach so the dish stays full and busy until the clock ends.
	spec.goal = 0.9 if _with_stand else 2.0
	_sim = DishSim.new(
		spec, MutationRules.params(levels, LateRun.many_runs()), SimRng.new(42 + _runs)
	)
	_bot = BotPlayer.new(SimRng.new(7 + _runs))
	_view.sim = _sim
	_backdrop.sim = _sim
	_runs += 1


func _line(name: String, values: PackedInt64Array) -> void:
	if values.is_empty():
		return
	var sorted: Array = Array(values)
	sorted.sort()
	var total: int = 0
	for value: int in values:
		total += value
	var average_ms: float = float(total) / float(values.size()) / 1000.0
	@warning_ignore("integer_division")
	var median: int = sorted[sorted.size() / 2]
	var p95: int = sorted[int(float(sorted.size()) * 0.95)]
	var p99: int = sorted[int(float(sorted.size()) * 0.99)]
	var worst: int = sorted[sorted.size() - 1]
	print(
		(
			"BENCH %s ms: avg=%.3f median=%.3f p95=%.3f p99=%.3f max=%.3f (%d samples)"
			% [
				name,
				average_ms,
				median / 1000.0,
				p95 / 1000.0,
				p99 / 1000.0,
				worst / 1000.0,
				values.size()
			]
		)
	)


func _report() -> void:
	print("BENCH gpu ms: avg=%.3f" % (_gpu_ms / float(maxi(_frame_usec.size(), 1))))
	print(
		(
			"BENCH dish=%d runs=%d peak_tips=%d cells=%d coverage=%.0f%%"
			% [_dish + 1, _runs, _peak_tips, _sim.grid.mycelium_cells, _sim.grid.coverage() * 100.0]
		)
	)
	_line("frame", _frame_usec)
	_line("sim step", _step_usec)
	print(
		(
			"BENCH monitors: process_ms=%.3f nodes=%d draw_calls=%d static_mem_mb=%.1f"
			% [
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			]
		)
	)
