extends Node
## Eyes and hands of the scripted playtest: real key, gamepad and mouse events, screenshots
## and the checks of what is on screen.

const OUT_DIR: String = "res://out/autoplay"

var _shot_index: int = 0
var _failed: bool = false
var _last_usec: int = 0


## Real seconds, shorter while the campaign runs fast. A hit stop must not stretch them.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds / maxf(Engine.time_scale, 1.0), true, false, true).timeout


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


## Window position of a dish grid point, for mouse events.
func _window_point(game: Node, grid_point: Vector2) -> Vector2:
	var canvas: Vector2 = game.call("grid_to_screen", grid_point)
	return get_tree().root.get_final_transform() * canvas


func _mouse_move(at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = Vector2.ONE
	Input.parse_input_event(event)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	Input.parse_input_event(event)


## Short tap on a grid point: drops the spore or bursts a patch.
func _click(game: Node, grid_point: Vector2) -> void:
	var at: Vector2 = _window_point(game, grid_point)
	_mouse_move(at)
	await _wait(0.03)
	_mouse_button(at, true)
	await _wait(0.05)
	_mouse_button(at, false)
	await _wait(0.05)


## Press and hold on a grid point: pulls the hyphae toward it.
func _hold_at(game: Node, grid_point: Vector2, seconds: float) -> void:
	var at: Vector2 = _window_point(game, grid_point)
	_mouse_move(at)
	await _wait(0.02)
	_mouse_button(at, true)
	await _wait(seconds)
	_mouse_button(at, false)
	await _wait(0.03)


## Fast stroke between two grid points: prunes what it crosses.
func _swipe(game: Node, from: Vector2, to: Vector2) -> void:
	var start: Vector2 = _window_point(game, from)
	var finish: Vector2 = _window_point(game, to)
	_mouse_move(start)
	await _wait(0.02)
	_mouse_button(start, true)
	for step: int in range(1, 5):
		await get_tree().process_frame
		_mouse_move(start.lerp(finish, float(step) / 4.0))
	await get_tree().process_frame
	_mouse_button(finish, false)
	await _wait(0.05)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_shot_index += 1
	var file: String = "%s/%02d_%s.png" % [OUT_DIR, _shot_index, label]
	var error: Error = image.save_png(ProjectSettings.globalize_path(file))
	if error != OK:
		_fail("cannot save %s" % file)
	# Writing the file is not the game's time.
	_last_usec = Time.get_ticks_usec()


func _expect_scene(scene_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.name != scene_name:
		_fail("expected scene %s, got %s" % [scene_name, scene.name if scene != null else "null"])


func _expect_node(node_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.find_child(node_name, true, false) == null:
		_fail("expected node %s on screen" % node_name)


func _fail(message: String) -> void:
	_failed = true
	printerr("AUTOPLAY FAIL: %s" % message)
