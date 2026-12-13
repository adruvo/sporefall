extends Node
## What a phone needs on top of the desktop game: the Android back button, safe area
## changes, and development arguments. No game rules here. See docs/mobile.md.

const POLL_SECONDS: float = 0.5

var _insets: Vector4 = Vector4.ZERO
var _poll_left: float = 0.0
var _pretend: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Back must never close the app in the middle of a game.
	get_tree().quit_on_go_back = false
	var arguments: PackedStringArray = DevTools.user_arguments()
	_pretend = not DevTools.argument(arguments, "--phone").is_empty()
	var safe: PackedFloat64Array = DevTools.argument(arguments, "--safe-area").split_floats(",")
	if safe.size() == 4:
		SafeArea.forced = Vector4(safe[0], safe[1], safe[2], safe[3])
	if _pretend:
		InputHints.set_device(InputGlyphs.Device.TOUCH)
	if not DevTools.argument(arguments, "--frame-stats").is_empty():
		add_child(FrameStats.new())
	_insets = SafeArea.window_insets()
	get_tree().root.size_changed.connect(_on_size_changed)


## True on phones and tablets, and on desktop with --phone (to look at the phone UI).
func is_phone() -> bool:
	return _pretend or OS.has_feature("mobile")


## Desktop preview and tests.
func pretend_phone(on: bool) -> void:
	_pretend = on


func _process(delta: float) -> void:
	# Turning a phone by 180 degrees moves the notch without any size change.
	_poll_left -= delta
	if _poll_left > 0.0:
		return
	_poll_left = POLL_SECONDS
	var now: Vector4 = SafeArea.window_insets()
	if now != _insets:
		_insets = now
		_announce()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		press_back()


## Back does what Escape does: every screen already closes, cancels or pauses on it.
func press_back() -> void:
	InputHints.locked = true
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		get_tree().root.push_input(event)
	InputHints.locked = false


func _on_size_changed() -> void:
	_insets = SafeArea.window_insets()
	# After the containers know the new size.
	_announce.call_deferred()


func _announce() -> void:
	SafeArea.refresh(get_tree())
	Events.safe_area_changed.emit()
