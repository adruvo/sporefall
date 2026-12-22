class_name Parts
extends RefCounted
## Small pieces that several screens are built from.


## Darkens what lies behind a screen.
static func dim(screen: Control, amount: float) -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(Palette.BACKGROUND_DEEP, amount)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(shade)


static func label(parent: Control, variation: StringName, text: String) -> Label:
	var made: Label = Label.new()
	made.theme_type_variation = variation
	made.text = text
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made
