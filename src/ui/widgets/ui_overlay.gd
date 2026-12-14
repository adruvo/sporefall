class_name UiOverlay
extends RefCounted
## Opens a modal overlay above a screen: the content below cannot take focus or clicks
## until the overlay closes, then focus returns to where it was.

const META_FOCUS: StringName = &"overlay_restore_focus"
const META_BLOCKED: StringName = &"overlay_blocked"


## blocked is the content to lock, overlay is added to parent (a sibling of blocked).
static func open(blocked: Control, overlay: Control, parent: Node) -> void:
	var viewport: Viewport = blocked.get_viewport()
	var focused: Control = viewport.gui_get_focus_owner() if viewport != null else null
	# A control of an overlay that is closing right now must not get the focus back.
	if focused != null and not blocked.is_ancestor_of(focused):
		focused = null
	if focused != null:
		overlay.set_meta(META_FOCUS, focused)
	overlay.set_meta(META_BLOCKED, blocked)
	blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	parent.add_child(overlay)


static func close(overlay: Control) -> void:
	var blocked_held: Variant = null
	if overlay.has_meta(META_BLOCKED):
		blocked_held = overlay.get_meta(META_BLOCKED)
	if is_instance_valid(blocked_held):
		var blocked: Control = blocked_held
		blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var held: Variant = overlay.get_meta(META_FOCUS) if overlay.has_meta(META_FOCUS) else null
	overlay.queue_free()
	if not is_instance_valid(held):
		return
	var focused: Control = held
	if focused.is_inside_tree():
		Audio.quiet_ui()
		focused.grab_focus(InputHints.device == InputGlyphs.Device.TOUCH)


## Moves focus without the hover sound, for focus a screen sets by itself.
static func focus(control: Control) -> void:
	Audio.quiet_ui()
	control.grab_focus(InputHints.device == InputGlyphs.Device.TOUCH)


## A large button of a card, full width. The primary one is the green next step.
static func card_button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 80.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button
