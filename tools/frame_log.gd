extends Node
## Walks the way of a player from the first picture into a run and names every slow frame:
## boot screen, menu, the way into the dish, then the bot plays.
##
## Run: godot --path . -- --frames=20        20 seconds of play

const SLOW_MS: float = 33.0

var argument: String = "20"

var _last: int = 0
var _where: String = "start"
var _worst: Dictionary[String, float] = {}
var _frames: Dictionary[String, int] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	print("FRAMES first frame at %d ms" % Time.get_ticks_msec())
	_walk()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var spent: float = float(now - _last) / 1000.0
	_last = now
	var longest: float = _worst.get(_where, 0.0)
	var count: int = _frames.get(_where, 0)
	_worst[_where] = maxf(longest, spent)
	_frames[_where] = count + 1
	if spent > SLOW_MS:
		print("FRAMES %5d ms: %s, frame of %.0f ms" % [Time.get_ticks_msec(), _where, spent])


func _walk() -> void:
	_where = "boot"
	while get_tree().current_scene == null or get_tree().current_scene is BootScreen:
		await get_tree().process_frame
	print("FRAMES menu at %d ms" % Time.get_ticks_msec())
	_where = "menu"
	await _wait(4.0)
	_where = "into the dish"
	SceneRouter.go_to_game()
	await SceneRouter.scene_changed
	await _wait(0.5)
	_where = "play"
	var hand: GDScript = load("res://tools/frame_player.gd")
	var player: Node = hand.new()
	add_child(player)
	await _wait(argument.to_float())
	for part: String in _worst:
		print("FRAMES %s: %d frames, longest %.1f ms" % [part, _frames[part], _worst[part]])
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
