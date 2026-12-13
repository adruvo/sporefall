extends Node
## Performance bench of the real hot path: a fully mutated colony on the hardest tier of
## dish 1, played by the bot, stepped at the sim rate and drawn through the dish shader
## with vsync off. Prints frame times and the cost of one sim step.
##
## Run: tools\bench.cmd 900          (or: godot --path . -- --bench=900)
##      tools\bench.cmd 900uv        the same for dish 2 with two lamps
## Works with --headless too (then only script time is measured, nothing is drawn).

const WARMUP_FRAMES: int = 60

## Measured frame count from --bench=N.
var argument: String = "900"

var _sim: DishSim
var _bot: BotPlayer
var _view: DishView
var _fx: RunFx
var _ticker: FixedTick = FixedTick.new(DishSim.TICKS_PER_SECOND)
var _measured: int = 900
var _frame: int = 0
var _runs: int = 0
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _step_usec: PackedInt64Array = PackedInt64Array()
var _last_usec: int = 0
var _peak_tips: int = 0


func _ready() -> void:
	_measured = maxi(argument.to_int(), 60)
	var scene: Node = get_tree().current_scene
	if scene is CanvasItem:
		var canvas: CanvasItem = scene
		canvas.visible = false
	if scene != null:
		scene.process_mode = Node.PROCESS_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_view = DishView.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_fx = RunFx.new(_view.overlay, ScreenShake.new(), get_tree())
	_start_run()
	_last_usec = Time.get_ticks_usec()


func _process(delta: float) -> void:
	_bot.act(_sim)
	for tick: int in _ticker.advance(minf(delta, 0.1)):
		var before: int = Time.get_ticks_usec()
		_sim.step()
		if _frame > WARMUP_FRAMES:
			_step_usec.append(Time.get_ticks_usec() - before)
	_fx.consume(_sim)
	_peak_tips = maxi(_peak_tips, _sim.tip_count)
	if _sim.phase == DishSim.Phase.ENDED:
		_start_run()
	var now: int = Time.get_ticks_usec()
	_frame += 1
	if _frame > WARMUP_FRAMES:
		_frame_usec.append(now - _last_usec)
	_last_usec = now
	if _frame >= WARMUP_FRAMES + _measured:
		_report()
		get_tree().quit(0)


func _start_run() -> void:
	var levels: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		levels[def.id] = def.max_level
	var dish: int = DishDefs.DISH_UV if argument.ends_with("uv") else DishDefs.DISH_AGAR
	var spec: DishSpec = DishDefs.spec(dish, DishDefs.MAX_TIER)
	# The goal is out of reach so the dish stays full and busy until the clock ends.
	spec.goal = 2.0
	_sim = DishSim.new(spec, MutationRules.params(levels), SimRng.new(42 + _runs))
	_bot = BotPlayer.new(SimRng.new(7 + _runs))
	_view.sim = _sim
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
	var p95: int = sorted[int(float(sorted.size()) * 0.95)]
	var p99: int = sorted[int(float(sorted.size()) * 0.99)]
	var worst: int = sorted[sorted.size() - 1]
	print(
		(
			"BENCH %s ms: avg=%.3f p95=%.3f p99=%.3f max=%.3f (%d samples)"
			% [name, average_ms, p95 / 1000.0, p99 / 1000.0, worst / 1000.0, values.size()]
		)
	)


func _report() -> void:
	print(
		(
			"BENCH runs=%d peak_tips=%d cells=%d coverage=%.0f%%"
			% [_runs, _peak_tips, _sim.grid.mycelium_cells, _sim.grid.coverage() * 100.0]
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
