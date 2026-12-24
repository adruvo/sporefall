class_name FruitBrush
extends RefCounted
## Fruiting bodies as they grow in the wild: a tuft of thin bent stems out of one spot, each
## with a small ribbed bell that lets the light through. Every dish breeds its own shape.

## Width of a bell, its height, how far the foot of it flares, and the length of the stems, as
## shares of the unit. One row for each dish.
const BREEDS: Array[Vector4] = [
	Vector4(0.42, 0.46, 0.18, 1.45),
	Vector4(0.24, 0.62, 0.05, 1.7),
	Vector4(0.52, 0.26, 0.3, 1.2),
	Vector4(0.34, 0.4, -0.12, 1.35),
	Vector4(0.6, 0.2, -0.05, 1.05),
	Vector4(0.3, 0.72, 0.24, 1.8),
]
const RIBS: int = 5
const CURVE: int = 8


## grow is 0 to 1; seed_of keeps every tuft different and the same in each picture.
static func tuft(
	canvas: CanvasItem, at: Vector2, unit: float, grow: float, dish: int, seed_of: int
) -> void:
	var stems: int = 3 + seed_of % 3
	_oval(canvas, at + Vector2(unit * 0.4, unit * 0.12), unit * 0.95, 0.36, Color(0, 0, 0, 0.34))
	# The back ones first, so that the front ones stand before them.
	for index: int in stems:
		var turn: float = _noise(seed_of * 7 + index)
		var side: float = (float(index) + 0.5) / float(stems) * 2.0 - 1.0
		if index % 2 == 1:
			side = -side
		var late: float = clampf(grow * 1.35 - 0.35 * float(index) / float(stems), 0.0, 1.0)
		if late <= 0.02:
			continue
		var tall: float = unit * BREEDS[dish].w * lerpf(1.0, 0.55, float(index) / float(stems))
		tall *= lerpf(0.8, 1.15, turn) * late
		var foot: Vector2 = at + Vector2(side * unit * 0.16, float(index) * unit * 0.04)
		var head: Vector2 = foot + Vector2(side * unit * (0.35 + 0.4 * turn) * late, -tall)
		_stem(canvas, foot, head, unit * 0.075, dish)
		_bell(canvas, head, unit * lerpf(0.75, 1.1, turn) * late, side * 0.4, dish)


## A thin tube that rises straight and bends outwards.
static func _stem(canvas: CanvasItem, foot: Vector2, head: Vector2, half: float, dish: int) -> void:
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	var lit: PackedVector2Array = PackedVector2Array()
	var low: Color = Palette.mycelium_deep(dish).lerp(Palette.mycelium(dish), 0.35)
	var high: Color = Palette.mycelium_hot(dish).darkened(0.12)
	var tones: PackedColorArray = PackedColorArray()
	for step: int in CURVE:
		var share: float = float(step) / float(CURVE - 1)
		var spot: Vector2 = Vector2(
			lerpf(foot.x, head.x, share * share), lerpf(foot.y, head.y, share)
		)
		var wide: float = half * lerpf(1.5, 0.75, share)
		left.append(spot - Vector2(wide, 0.0))
		right.append(spot + Vector2(wide, 0.0))
		lit.append(spot - Vector2(wide * 0.35, 0.0))
		tones.append(low.lerp(high, share))
	right.reverse()
	var back: PackedColorArray = tones.duplicate()
	back.reverse()
	for index: int in back.size():
		back[index] = back[index].darkened(0.25)
	canvas.draw_polygon(left + right, tones + back)
	canvas.draw_polyline(lit, Color(high, 0.55), maxf(half * 0.5, 1.0), true)


## The bell: dark inside, brighter towards the crown, thin ribs down to a ragged foot.
static func _bell(canvas: CanvasItem, crown: Vector2, unit: float, lean: float, dish: int) -> void:
	var breed: Vector4 = BREEDS[dish]
	var wide: float = unit * breed.x
	var tall: float = unit * breed.y
	var life: Color = Palette.mycelium(dish)
	var hot: Color = Palette.mycelium_hot(dish)
	var deep: Color = Palette.mycelium_deep(dish)
	canvas.draw_set_transform(crown, lean, Vector2.ONE)
	var inside: PackedVector2Array = PackedVector2Array()
	for step: int in 14:
		var angle: float = TAU * float(step) / 14.0
		var out: Vector2 = Vector2(cos(angle) * wide * 0.96, sin(angle) * wide * 0.24)
		inside.append(out + Vector2(0.0, tall * 0.72))
	canvas.draw_colored_polygon(inside, deep.darkened(0.55))
	var line: PackedVector2Array = PackedVector2Array()
	var tones: PackedColorArray = PackedColorArray()
	var steps: int = 9
	for side: float in [-1.0, 1.0]:
		for index: int in steps:
			var share: float = float(index if side < 0.0 else steps - 1 - index) / float(steps - 1)
			var spot: Vector2 = Vector2(
				side * wide * _outline(share, breed.z), tall * (share - 0.28)
			)
			# The left side stands in the light, the foot is thin and lets it through.
			line.append(spot)
			var tone: Color = life.lerp(hot, 0.35 + 0.6 * (1.0 - share))
			if side > 0.0:
				tone = life.lerp(deep, 0.25 * share)
			tones.append(tone.lerp(hot, 0.5 * smoothstep(0.78, 1.0, share)))
	canvas.draw_polygon(line, tones)
	for rib: int in RIBS:
		var at: float = (float(rib) + 1.0) / float(RIBS + 1) * 2.0 - 1.0
		var ridge: PackedVector2Array = PackedVector2Array()
		for step: int in 5:
			var share: float = 0.22 + 0.76 * float(step) / 4.0
			ridge.append(
				Vector2(
					at * wide * _outline(share, breed.z),
					tall * (share - 0.28 + 0.04 * (1.0 - at * at))
				)
			)
		canvas.draw_polyline(ridge, Color(deep.darkened(0.2), 0.32), maxf(unit * 0.022, 1.0), true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Half the width of a bell at a share of its height.
static func _outline(share: float, flare: float) -> float:
	return pow(share, 0.55) * (1.0 - absf(flare)) + maxf(flare, 0.0) * pow(share, 4.0)


static func _oval(canvas: CanvasItem, at: Vector2, radius: float, flat: float, tone: Color) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, flat))
	canvas.draw_circle(Vector2.ZERO, radius, tone, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _noise(number: int) -> float:
	return fposmod(sin(float(number) * 12.9898) * 43758.5453, 1.0)
