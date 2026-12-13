class_name SafeArea
extends RefCounted
## Keeps the UI away from notches, rounded corners and system bars. Backgrounds still fill
## the whole screen; only the controls given to keep() are inset.
##
##   SafeArea.keep(_content)               a full rect control stays inside the safe area
##   SafeArea.insets(self)                 left, top, right, bottom in canvas units

const GROUP: StringName = &"safe_area"

## Insets in window pixels (left, top, right, bottom) for tests and for a desktop preview
## with --safe-area=0,90,0,40. Negative x means: ask the system.
static var forced: Vector4 = Vector4(-1.0, 0.0, 0.0, 0.0)


## Insets of the screen in canvas units of the control's viewport.
static func insets(control: CanvasItem) -> Vector4:
	if not control.is_inside_tree():
		return Vector4.ZERO
	var window_size: Vector2 = Vector2(control.get_window().size)
	return to_canvas(window_insets(), window_size, control.get_viewport_rect().size)


## Insets in window pixels. Zero on desktop, where windows have no cut corners.
static func window_insets() -> Vector4:
	if forced.x >= 0.0:
		return forced
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	return from_rect(safe, Vector2(DisplayServer.window_get_size()))


static func from_rect(safe: Rect2, window_size: Vector2) -> Vector4:
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return Vector4.ZERO
	return Vector4(
		maxf(safe.position.x, 0.0),
		maxf(safe.position.y, 0.0),
		maxf(window_size.x - safe.end.x, 0.0),
		maxf(window_size.y - safe.end.y, 0.0)
	)


static func to_canvas(pixels: Vector4, window_size: Vector2, canvas_size: Vector2) -> Vector4:
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return Vector4.ZERO
	var scale: Vector2 = canvas_size / window_size
	return Vector4(pixels.x * scale.x, pixels.y * scale.y, pixels.z * scale.x, pixels.w * scale.y)


## Fills the parent minus the insets, now and whenever the screen or the insets change.
static func keep(control: Control) -> void:
	control.add_to_group(GROUP)
	control.tree_entered.connect(_fit.bind(control))
	_fit(control)


## Called by the Mobile autoload when the screen or the notch changed.
static func refresh(tree: SceneTree) -> void:
	for node: Node in tree.get_nodes_in_group(GROUP):
		if node is Control:
			var control: Control = node
			_fit(control)


static func _fit(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge: Vector4 = insets(control)
	control.offset_left = edge.x
	control.offset_top = edge.y
	control.offset_right = -edge.z
	control.offset_bottom = -edge.w
