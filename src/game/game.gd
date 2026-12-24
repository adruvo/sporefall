class_name Game
extends Control
## The lab bench: one dish, one run at a time. Reads the pointer, steps the sim at a fixed
## rate, shows it, and walks the loop run -> summary -> mutations -> next run. All rules
## are in src/sim.

enum Mode { READY, RUNNING, TAKEOVER, SUMMARY }

const PAD_SPEED: float = 80.0
const TAKEOVER_SECONDS: float = 5.6
## From here on a press skips ahead to the stamp. Late enough that the clicks of the last
## seconds of a run do not throw the celebration away.
const TAKEOVER_SKIP_AFTER: float = 3.0
const CRACK_FROM: float = 0.5
## A stall of the computer must not swallow the celebration.
const TAKEOVER_MAX_STEP: float = 0.1
const SUMMARY_DELAY: float = 0.7
## How dark the dish gets behind the numbers of a run that did not take it.
const SUMMARY_DIM: float = 0.3

var _sim: DishSim
var _mode: Mode = Mode.READY
var _dish: int = 0
var _ticker: FixedTick = FixedTick.new(DishSim.TICKS_PER_SECOND)
var _shake: ScreenShake = ScreenShake.new()
var _gesture: GestureReader = GestureReader.new()
var _fx: RunFx
var _clock: float = 0.0
var _pad_mode: bool = false
var _pad_cursor: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
var _pointer: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
var _takeover_time: float = 0.0
var _overgrowth: Overgrowth
var _stage: TakeoverStage
var _overrun: Overrun
var _fruit_note: int = 0
var _coach: RunCoach
## The next mark on the rim, moves on while the run plays.
var _goal: float = 0.0
## Marks of coverage passed in this run. The last one is passed only once, however long the
## dish still has to be held above it.
var _marks: int = 0
var _passed: float = 0.0
var _result: RunResult
var _beaten: PackedStringArray = PackedStringArray()
var _was_consumed_before: bool = false
## The dish is eaten for the first time: it stays on the bench until the player goes on.
var _lingers: bool = false
var _pause_menu: PauseMenu
var _leaving: bool = false

var _backdrop: Backdrop
var _content: Control
var _view: DishView
var _hud: GameHud


func _ready() -> void:
	_backdrop = Backdrop.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SafeArea.keep(_content)
	add_child(_content)
	_view = DishView.new()
	_view.name = "Dish"
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.offset_left = GameHud.PANEL_WIDTH + GameHud.EDGE
	_view.offset_right = -GameHud.PANEL_WIDTH - GameHud.EDGE
	_view.offset_top = 26.0
	_view.offset_bottom = -26.0
	_content.add_child(_view)
	_hud = GameHud.new()
	_content.add_child(_hud)
	_hud.pause_pressed.connect(open_pause)
	_hud.mutations_pressed.connect(open_mutations)
	_hud.dish_step_pressed.connect(_on_dish_step)
	_fx = RunFx.new(_view.overlay, _shake, get_tree())
	_coach = RunCoach.new(_view.overlay)
	Audio.play_ambience()
	_new_run()
	Juice.reveal([_backdrop, _view])


func _process(delta: float) -> void:
	_clock += delta
	_move_pad_cursor(delta)
	_gesture.idle(_clock)
	match _mode:
		Mode.RUNNING:
			_play(delta)
		Mode.TAKEOVER:
			_play_takeover(delta)
	_shake.strength = Settings.data.screen_shake
	_view.shake_offset = _shake.update(delta)
	_backdrop.glow = maxf(_sim.grid.coverage() * 0.7, _view.takeover)
	_place_backdrop()
	_place_hud()
	Audio.set_growth(_sim.grid.coverage() if _mode == Mode.RUNNING else 0.0)
	_hud.refresh(_sim, SaveProfile.biomass(Save.data))
	_update_pointer()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and _pause_menu == null:
		get_viewport().set_input_as_handled()
		open_pause()
		return
	if _mode == Mode.TAKEOVER and _is_go_on(event):
		get_viewport().set_input_as_handled()
		_skip_takeover()
		return
	if _mode != Mode.READY and _mode != Mode.RUNNING:
		return
	if event.is_action_pressed(&"page_prev") or event.is_action_pressed(&"page_next"):
		_on_dish_step(-1 if event.is_action_pressed(&"page_prev") else 1)
	elif event.is_action_pressed(&"action_primary"):
		_use_pad()
		_pointer_button(true, false)
	elif event.is_action_released(&"action_primary"):
		_pointer_button(false, false)
	elif event.is_action_pressed(&"action_secondary"):
		_use_pad()
		if _mode == Mode.READY:
			open_mutations()
		else:
			_pointer_button(true, true)
	elif event.is_action_released(&"action_secondary"):
		_pointer_button(false, true)


## Mouse and touch land here: the scene root is the control under the dish.
func _gui_input(event: InputEvent) -> void:
	if _mode == Mode.TAKEOVER and event is InputEventMouseButton and event.is_pressed():
		_skip_takeover()
	if _mode != Mode.READY and _mode != Mode.RUNNING:
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		_pad_mode = false
		_pointer = _to_grid(motion.position)
		_gesture.move(_pointer, _clock)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		var cut: bool = button.button_index == MOUSE_BUTTON_RIGHT
		if button.button_index != MOUSE_BUTTON_LEFT and not cut:
			return
		_pad_mode = false
		_pointer = _to_grid(button.position)
		_pointer_button(button.pressed, cut)


func _notification(what: int) -> void:
	# Pause when the window loses focus or the app goes to the background.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and not DevTools.is_automated() and _mode == Mode.RUNNING:
			# Deferred: the tree cannot take the menu while it passes the notification on.
			open_pause.call_deferred()


func sim() -> DishSim:
	return _sim


func mode() -> Mode:
	return _mode


func dish_view() -> DishView:
	return _view


func is_pause_open() -> bool:
	return _pause_menu != null


## Screen position of a grid point, for scripted playtests that click the dish.
func grid_to_screen(grid_point: Vector2) -> Vector2:
	return _view.get_global_transform_with_canvas() * _view.grid_to_local(grid_point)


func open_pause() -> void:
	if _pause_menu != null or _leaving or SceneRouter.is_transitioning:
		return
	if _mode == Mode.SUMMARY or _mode == Mode.TAKEOVER:
		return
	_gesture.cancel()
	get_tree().paused = true
	Events.pause_changed.emit(true)
	_pause_menu = PauseMenu.new()
	_pause_menu.resumed.connect(_on_resumed)
	_pause_menu.menu_requested.connect(_on_menu_requested)
	UiOverlay.open(_content, _pause_menu, self)


## Opens the mutation web. Only between runs: before the spore drops or after a summary.
func open_mutations() -> void:
	if _mode == Mode.RUNNING or _mode == Mode.TAKEOVER or _has_overlay():
		return
	_mode = Mode.SUMMARY
	var web: MutationWeb = MutationWeb.new()
	web.closed.connect(_new_run)
	_hud.visible = false
	UiOverlay.open(_content, web, self)


## Grid position of a point given in this control's coordinates.
func _to_grid(local_point: Vector2) -> Vector2:
	var to_view: Transform2D = (
		_view.get_global_transform().affine_inverse() * get_global_transform()
	)
	return _view.local_to_grid(to_view * local_point)


func _has_overlay() -> bool:
	return _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED


## Highest dish this build lets the player enter. The demo stops at the first one.
func _max_dish() -> int:
	if not Platform.entitlements.is_full_game():
		return 0
	return SaveProfile.top_dish(Save.data)


func _new_run() -> void:
	_dish = mini(SaveProfile.current_dish(Save.data), _max_dish())
	_backdrop.dish = _dish
	var dish_runs: int = SaveProfile.dish_runs(Save.data, _dish)
	var tier: int = DishDefs.tier_for_runs(dish_runs, _dish)
	var params: RunParams = MutationRules.params(
		SaveProfile.mutation_levels(Save.data), SaveProfile.practice_by_dish(Save.data)
	)
	var seed_value: int = hash([GameConfig.GAME_ID, SaveProfile.runs(Save.data), _dish])
	_sim = DishSim.new(DishDefs.spec(_dish, tier), params, SimRng.new(seed_value))
	_was_consumed_before = SaveProfile.dish_consumed(Save.data, _dish)
	_view.sim = _sim
	_backdrop.sim = _sim
	_view.dimmed = 0.0
	_view.scale = Vector2.ONE
	_clear_stage()
	_hud.visible = true
	_mode = Mode.READY
	_ticker.reset()
	_gesture.cancel()
	_coach.start_run()
	var best: float = SaveProfile.dish_best(Save.data, _dish)
	_view.overlay.best = best
	_goal = DishGoals.next_after(best)
	_passed = 0.0
	_marks = 0
	_hud.set_run_info(
		_dish,
		SaveProfile.runs(Save.data) + 1,
		_goal,
		_max_dish() > 0,
		SaveProfile.dish_feats(Save.data, _dish)
	)
	_hud.set_dish_steps(_dish > 0, _dish < _max_dish())
	_show_lessons()
	_hud.set_ready_mode(true)
	_hud.set_hint("HINT_DROP")
	var news: String = ""
	if (
		(tier > 0 or _dish > DishDefs.DISH_AGAR)
		and SaveProfile.mark_hint(Save.data, "news_%d_%d" % [_dish, tier])
	):
		news = DishDefs.tier_news_key(_dish, tier)
	_hud.set_news(news)


func _play(delta: float) -> void:
	_sim.set_steer(_gesture.is_steering(), _pointer.x, _pointer.y)
	var cuts: PackedVector2Array = _gesture.take_cuts()
	for index: int in range(0, cuts.size() - 1, 2):
		_view.overlay.add_trail_point(cuts[index])
		_view.overlay.add_trail_point(cuts[index + 1])
		_sim.prune(cuts[index], cuts[index + 1])
	if _gesture.take_tap():
		_try_burst(_gesture.tap_position)
	for tick: int in _ticker.advance(delta):
		_sim.step()
	_fx.consume(_sim)
	_check_goal()
	_hud.set_hint(_coach.update(_sim, Save.data, delta))
	_show_lessons()
	if _sim.phase == DishSim.Phase.ENDED:
		_on_run_ended()


func _try_burst(at: Vector2) -> void:
	if _sim.burst(at.x, at.y):
		SaveProfile.mark_hint(Save.data, "did_burst")
		return
	_view.overlay.add_glow(at, 5.0, Color(Palette.TEXT_DIM, 0.8), 0.3)


func _pointer_button(pressed: bool, cut: bool) -> void:
	if not pressed:
		_gesture.release(_pointer, _clock)
		return
	if _mode == Mode.READY:
		if not cut and _sim.drop_spore(_pointer.x, _pointer.y):
			_hud.set_hint("", true)
			_mode = Mode.RUNNING
			_hud.set_ready_mode(false)
			_fx.consume(_sim)
		elif not cut:
			Audio.play_ui(&"ui_error")
		return
	_gesture.press(_pointer, _clock, cut)


func _use_pad() -> void:
	if not _pad_mode:
		_pad_mode = true
		_pad_cursor = _clamp_to_dish(_pointer)
	_pointer = _pad_cursor


func _move_pad_cursor(delta: float) -> void:
	if _mode != Mode.READY and _mode != Mode.RUNNING:
		return
	if _has_overlay() or get_tree().paused:
		return
	var move: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if move == Vector2.ZERO:
		return
	_use_pad()
	_pad_cursor = _clamp_to_dish(_pad_cursor + move * PAD_SPEED * delta)
	_pointer = _pad_cursor
	_gesture.move(_pointer, _clock)


func _clamp_to_dish(point: Vector2) -> Vector2:
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	return middle + (point - middle).limit_length(DishGrid.RADIUS - 1.0)


func _update_pointer() -> void:
	var overlay: DishOverlay = _view.overlay
	overlay.pointer_grid = _pointer
	overlay.pointer_energy = _sim.energy / maxf(_sim.params.energy_max, 1.0)
	var inside: bool = DishGrid.inside_dish(_pointer.x, _pointer.y)
	if _has_overlay() or not inside or (_mode != Mode.READY and _mode != Mode.RUNNING):
		overlay.pointer = DishOverlay.Pointer.HIDDEN
	elif _mode == Mode.READY:
		var free: bool = _sim.can_drop(_pointer.x, _pointer.y)
		overlay.pointer = DishOverlay.Pointer.DROP if free else DishOverlay.Pointer.DROP_BLOCKED
	elif _gesture.cutting:
		overlay.pointer = DishOverlay.Pointer.CUT
	elif _sim.is_steering():
		overlay.pointer = DishOverlay.Pointer.STEER
	elif not _gesture.pressed and _sim.can_burst(_pointer.x, _pointer.y):
		overlay.pointer = DishOverlay.Pointer.BURST
	else:
		overlay.pointer = DishOverlay.Pointer.IDLE


func marks_passed() -> int:
	return _marks


## A mark on the rim was reached for the first time: a small victory in the middle of a run.
func _check_goal() -> void:
	var share: float = _sim.grid.coverage()
	if _sim.consumed or share < _goal or _passed >= _goal:
		return
	_marks += 1
	_passed = _goal
	_goal = DishGoals.next_after(share)
	_hud.set_goal(_goal)
	_view.overlay.add_glow(_pointer, 30.0, Palette.mycelium(_dish), 0.8)
	Audio.play_sfx_pitched(&"buy", 1.26)


## The corner shows only the gestures the player has already been taught.
func _show_lessons() -> void:
	var taught: int = 0
	for lesson: String in ["did_steer", "did_burst", "did_prune"]:
		if not SaveProfile.hint_seen(Save.data, lesson):
			break
		taught += 1
	_hud.set_lessons(taught, _pad_mode)


func _on_run_ended() -> void:
	_gesture.cancel()
	_view.overlay.clear_marker()
	_hud.set_hint("", true)
	_result = RunResult.from_sim(_sim)
	_beaten = SaveProfile.record_run(Save.data, _result)
	Save.save_game()
	_report_to_platform()
	if _result.consumed:
		_mode = Mode.TAKEOVER
		_takeover_time = 0.0
		_overgrowth = Overgrowth.new(_sim.grid, _sim.origin, _sim.ticks)
		Audio.play_sfx(&"takeover")
		_hud.step_back(true)
		_stage = TakeoverStage.new()
		_stage.view = _view
		_stage.final = _dish == DishDefs.DISH_COUNT - 1
		# The dish moves once for its end. The last one keeps that for its breaking glass.
		if not _stage.final:
			_swing(0.12)
		_stage.stamped.connect(_on_stamped)
		_stage.fruited.connect(_on_fruited)
		_view.add_child(_stage)
		var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		_view.overlay.add_sparks(middle, 160, Palette.mycelium_hot(_dish), 90.0)
		return
	_mode = Mode.SUMMARY
	Audio.play_sfx(&"time_up")
	_hud.show_banner("BANNER_TIME", Palette.TEXT)
	await get_tree().create_timer(SUMMARY_DELAY, true, false, true).timeout
	if not _leaving:
		_show_summary()


## The wave runs through the veins, the rest of the dish is grown over, the fruits come up
## and the stamp comes down. The last dish cracks on top of it.
func _play_takeover(delta: float) -> void:
	var before: float = _view.takeover
	_takeover_time += minf(delta, TAKEOVER_MAX_STEP)
	var share: float = clampf(_takeover_time / TAKEOVER_SECONDS, 0.0, 1.0)
	_view.takeover = share
	for tick: int in _ticker.advance(delta):
		_overgrowth.step(int((0.45 - share) * TAKEOVER_SECONDS * DishSim.TICKS_PER_SECOND))
	_view.ticks_after = _overgrowth.tick - _sim.ticks
	var plan_at: float = TakeoverStage.FIRST_FRUIT - 0.02
	if before < plan_at and share >= plan_at:
		_stage.plan(_sim)
	if _stage.final:
		_view.crack = smoothstep(CRACK_FROM, 0.95, share)
		if before < CRACK_FROM and share >= CRACK_FROM:
			Audio.play_sfx(&"glass")
			_swing(0.09)
	if not Juice.reduced_motion:
		_view.pivot_offset = _view.size * 0.5
		_view.scale = Vector2.ONE * (1.0 + 0.035 * smoothstep(0.0, 0.8, share))
	if share < 1.0:
		return
	if _was_consumed_before:
		_show_summary()
	elif not _lingers:
		_lingers = true
		_hud.set_hint("HINT_LINGER")


## Only the end of a dish moves the picture (ScreenShake), with a short stop of time.
func _swing(stop_seconds: float) -> void:
	if _shake.swing():
		HitStop.trigger(get_tree(), stop_seconds)


func is_lingering() -> bool:
	return _lingers


static func _is_go_on(event: InputEvent) -> bool:
	return event.is_action_pressed(&"action_primary") or event.is_action_pressed(&"ui_accept")


## A press goes on: to the stamp while the wave still runs, to the numbers once it is over.
func _skip_takeover() -> void:
	if _lingers:
		_show_summary()
		return
	if _takeover_time > TAKEOVER_SKIP_AFTER:
		_takeover_time = maxf(_takeover_time, TAKEOVER_SECONDS * TakeoverStage.STAMP_AT)


func _on_stamped() -> void:
	Audio.play_sfx(&"stamp")


## Every fruit is one more note of the scale the food plays.
func _on_fruited(_at: Vector2) -> void:
	_fruit_note += 1
	Audio.play_sfx_pitched(&"fruit", RunFx.chain_pitch(1 + _fruit_note % 11) * 0.75)


func _clear_stage() -> void:
	_fruit_note = 0
	if _stage != null:
		_stage.queue_free()
		_stage = null
	if _overrun != null:
		_overrun.queue_free()
		_overrun = null


func _dish_middle() -> Vector2:
	var in_view: Vector2 = _view.dish_rect().get_center()
	return get_global_transform().affine_inverse() * (_view.get_global_transform() * in_view)


func _dish_radius() -> float:
	return _view.dish_rect().size.x * 0.5


func _place_backdrop() -> void:
	if _mode != Mode.TAKEOVER:
		_backdrop.place_dish(_dish_middle(), _dish_radius())


## The readouts live inside the safe area of the screen, the dish may swell for its end.
func _place_hud() -> void:
	if _mode == Mode.TAKEOVER:
		return
	var in_hud: Transform2D = _hud.get_global_transform().affine_inverse()
	_hud.set_dish_place(in_hud * (get_global_transform() * _dish_middle()), _dish_radius())


func _report_to_platform() -> void:
	if not GameConfig.platform_writes_allowed():
		return
	Platform.backend.add_stat_int(GameConfig.STAT_RUNS, 1)
	Platform.backend.add_stat_int(GameConfig.STAT_BIOMASS, _result.earned)
	if _result.consumed:
		Platform.backend.unlock_achievement(GameConfig.ACHIEVEMENT_FIRST_DISH)
	Platform.backend.store_stats()


func _show_summary() -> void:
	_mode = Mode.SUMMARY
	_lingers = false
	_hud.hide_banner()
	_hud.set_hint("", true)
	_hud.step_back(false)
	_hud.visible = false
	_view.dimmed = 0.0 if _result.consumed else SUMMARY_DIM
	var summary: RunSummary = RunSummary.create(_result, _beaten)
	summary.mutations_requested.connect(_after_summary.bind(true))
	summary.again_requested.connect(_after_summary.bind(false))
	UiOverlay.open(_content, summary, self)


func _after_summary(to_mutations: bool) -> void:
	if _result.consumed and not _was_consumed_before:
		var ending: EndScreen = EndScreen.create(_result.dish)
		ending.finished.connect(_after_ending)
		_hud.visible = false
		_view.dimmed = 0.0
		_stage.show_stamp = false
		if _dish == DishDefs.DISH_COUNT - 1 and _overrun == null:
			_overrun = Overrun.create(_dish_middle(), _dish_radius(), size)
			add_child(_overrun)
			Audio.play_sfx(&"glass")
		UiOverlay.open(_content, ending, self)
		return
	if to_mutations:
		_mode = Mode.READY
		open_mutations()
	else:
		_new_run()


func _after_ending(next_dish: bool) -> void:
	if next_dish:
		SaveProfile.set_current_dish(Save.data, mini(_result.dish + 1, _max_dish()))
		Save.save_game()
	_mode = Mode.READY
	open_mutations()


func _on_dish_step(direction: int) -> void:
	if _mode != Mode.READY:
		return
	var wanted: int = clampi(_dish + direction, 0, _max_dish())
	if wanted == _dish:
		return
	SaveProfile.set_current_dish(Save.data, wanted)
	_new_run()


func _on_resumed() -> void:
	_pause_menu = null
	get_tree().paused = false
	Events.pause_changed.emit(false)


func _on_menu_requested() -> void:
	_leaving = true
	if _mode == Mode.RUNNING:
		_sim.finish_now()
		SaveProfile.record_run(Save.data, RunResult.from_sim(_sim))
	Save.save_game()
	SceneRouter.go_to_menu()
