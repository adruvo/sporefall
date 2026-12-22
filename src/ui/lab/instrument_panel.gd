class_name InstrumentPanel
extends PanelContainer
## The housing of a readout: a milled metal case with a light upper edge and four screws.
## Everything inside is a normal container layout.

const INSET: float = 17.0


func _init() -> void:
	theme_type_variation = &"HudPanel"


func _draw() -> void:
	var top: float = 2.0
	draw_line(Vector2(24.0, top), Vector2(size.x - 24.0, top), Color(Palette.TEXT, 0.16), 2.0, true)
	for corner: Vector2 in [
		Vector2(INSET, INSET),
		Vector2(size.x - INSET, INSET),
		Vector2(INSET, size.y - INSET),
		size - Vector2(INSET, INSET)
	]:
		draw_circle(corner + Vector2(0.0, 1.5), 6.5, Color(0.0, 0.0, 0.0, 0.6), true, -1.0, true)
		draw_circle(corner, 5.5, Palette.OUTLINE.lightened(0.14), true, -1.0, true)
		var slot: Vector2 = Vector2.RIGHT.rotated(corner.x * 0.7 + corner.y) * 4.0
		draw_line(corner - slot, corner + slot, Palette.BACKGROUND_DEEP, 1.6, true)
