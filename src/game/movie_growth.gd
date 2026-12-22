class_name MovieGrowth
extends MovieBrush
## Scenes of MutationMovie for the first dish: growth, food, spores, rivals and the hand.
## Every scene is drawn twice and reads _with to show the difference.


func _scene_run_far() -> void:
	_mat(_at(0.06), _unit() * 0.2)
	var reach: float = 0.9 if _with else 0.42
	_thread(_at(0.08), _at(reach), _part(0.0, 0.9 if _with else 0.42), 0.05, _with or _t < 0.45)


func _scene_run_fast() -> void:
	_mat(_at(0.06), _unit() * 0.2)
	var speed: float = 1.0 if _with else 0.5
	for index: int in 2:
		var y: float = 0.32 + 0.36 * float(index)
		_thread(_at(0.08), _at(0.94, y), _t * speed, 0.04)


func _scene_thicken() -> void:
	var from: Vector2 = _at(0.05)
	_thread(from, _at(0.92), 1.0, 0.03)
	var fat: float = _t * (1.0 if _with else 0.42)
	for knot: int in 9:
		_mat(_at(0.06 + 0.1 * float(knot)), _unit() * 0.46 * fat * (1.0 - 0.05 * float(knot)))


func _scene_many_tips() -> void:
	_mat(_at(0.06), _unit() * 0.24)
	var count: int = 7 if _with else 3
	for index: int in count:
		var y: float = 0.5 if count == 1 else 0.06 + 0.88 * float(index) / float(count - 1)
		_thread(_at(0.08), _at(0.8 + 0.06 * float(index % 3), y), _t, 0.03)


func _scene_fork() -> void:
	var split: float = _part(0.35, 1.0)
	var knot: Vector2 = _thread(_at(0.03), _at(0.4), _part(0.0, 0.35), 0.0, split <= 0.0)
	var spread: float = 0.2 if _with else 0.5
	var reach: float = 0.96 if _with else 0.62
	if split > 0.0:
		_thread(knot, _at(reach, 0.5 - spread), split)
		_thread(knot, _at(reach, 0.5 + spread), split)


func _scene_eat() -> void:
	var bite: float = _part(0.0, 0.5)
	_mat(_at(0.05), _unit() * 0.2)
	_thread(_at(0.08), _at(0.6), bite, 0.05)
	if bite < 1.0:
		_food(_at(0.64), 1.5)
	else:
		_pay(_at(0.7), 18 if _with else 10, _part(0.5, 1.0))


func _scene_smell() -> void:
	_mat(_at(0.05, 0.7), _unit() * 0.2)
	_food(_at(0.72, 0.25), 0.2 if _with and _t > 0.86 else 1.3)
	_thread(
		_at(0.06, 0.7),
		_at(0.7, 0.28) if _with else _at(0.95, 0.75),
		_part(0.0, 0.85),
		0.12 if _with else 0.0
	)


func _scene_sprout() -> void:
	var bite: float = _part(0.0, 0.4)
	_thread(_at(0.03), _at(0.42), bite, 0.0, bite < 1.0)
	if bite < 1.0:
		_food(_at(0.44), 1.3)
		return
	var grown: float = _part(0.4, 0.95)
	_mat(_at(0.44), _unit() * (0.34 if _with else 0.16) * grown)
	for index: int in 7 if _with else 3:
		var angle: float = TAU * float(index) / (7.0 if _with else 3.0) + 0.3
		var out: Vector2 = Vector2.RIGHT.rotated(angle) * _unit() * (0.5 if _with else 0.34)
		_thread(_at(0.44), _at(0.44) + out * Vector2(1.5, 0.9), grown)


func _scene_chain() -> void:
	_thread(_at(0.02), _at(0.98), _t)
	for index: int in 4:
		var x: float = 0.18 + 0.22 * float(index)
		if _t < x:
			_food(_at(x), 1.1)
		elif _t < x + 0.2:
			_pay(_at(x), (10 + 9 * index) if _with else 10 + 3 * index, _t - x)


func _scene_zap() -> void:
	var spots: PackedFloat32Array = PackedFloat32Array([0.22, 0.44, 0.66, 0.88])
	_thread(_at(0.02), _at(0.22), _part(0.0, 0.35))
	for index: int in spots.size():
		var due: float = 0.35 + 0.14 * float(index)
		var eaten: bool = _t > due and (_with or index == 0)
		if not eaten:
			_food(_at(spots[index]), 1.2)
			continue
		_mat(_at(spots[index]), _unit() * 0.2)
		if _with and index > 0 and _t < due + 0.12:
			draw_line(
				_at(spots[index - 1]), _at(spots[index]), Color(Palette.nutrient(), 0.7), 12.0, true
			)
			draw_line(_at(spots[index - 1]), _at(spots[index]), Color.WHITE, 4.0, true)


func _scene_rich() -> void:
	_mat(_at(0.08), _unit() * 0.25)
	for index: int in 9 if _with else 4:
		var x: float = 0.24 + 0.72 * fposmod(float(index) * 0.618, 1.0)
		var y: float = 0.16 + 0.68 * fposmod(float(index) * 0.37 + 0.2, 1.0)
		_food(_at(x, y), 0.9 + 0.15 * sin(_time * 3.0 + float(index)))


func _burst(count: int, reach: float, patch: float = 0.12) -> void:
	_mat(_at(0.12), _unit() * 0.32)
	var fly: float = _part(0.12, 0.6)
	for index: int in count:
		var y: float = 0.5 if count == 1 else 0.12 + 0.76 * float(index) / float(count - 1)
		var x: float = reach - 0.12 * float((index * 2) % 3)
		_spore(_at(0.12), _at(x, y), fly + (_part(0.6, 1.0) if fly >= 1.0 else 0.0), patch)
	if _t < 0.14:
		draw_arc(_at(0.12), _unit() * 0.4 * (_t / 0.14), 0.0, TAU, 32, Palette.SPORE, 4.0, true)


func _scene_burst_more() -> void:
	_burst(6 if _with else 3, 0.6)


func _scene_burst_far() -> void:
	_burst(3, 0.95 if _with else 0.5)


func _scene_cloud() -> void:
	_burst(8 if _with else 4, 0.45 if _with else 0.9, 0.08 if _with else 0.13)


func _scene_recharge() -> void:
	var share: float = fposmod(_t * (2.6 if _with else 1.0), 1.0)
	_vial(_at(0.32), share, Palette.SPORE, 2.0)
	_mat(_at(0.74), _unit() * 0.32)
	if share < 0.24 and _t > 0.2:
		draw_arc(
			_at(0.74),
			_unit() * (0.2 + share * 2.0),
			0.0,
			TAU,
			32,
			Color(Palette.SPORE, 1.0 - share * 4.0),
			5.0,
			true
		)


func _scene_jump() -> void:
	var head: Vector2 = _thread(_at(0.03), _at(0.36), _part(0.0, 0.4), 0.05, _t < 0.42)
	if _with:
		var fly: float = _part(0.42, 0.66)
		_spore(head, _at(0.64), fly)
		_thread(_at(0.64), _at(0.95), _part(0.68, 1.0))


func _scene_twin() -> void:
	for side: int in 2 if _with else 1:
		var at: Vector2 = _at(0.2 if side == 0 else 0.8)
		_mat(at, _unit() * 0.4 * _part(0.1, 0.8))
		for arm: int in 5:
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 5.0 + float(side) * PI)
			_thread(at, at + out * _unit() * Vector2(0.8, 0.45), _part(0.1, 1.0))


func _scene_chew() -> void:
	var eaten: float = _t * (1.0 if _with else 0.4)
	_rival(_at(0.7), _unit() * 0.42 * (1.0 - 0.9 * eaten))
	for index: int in 3:
		_thread(_at(0.04), _at(0.42 + 0.24 * eaten, 0.25 + 0.25 * float(index)), 1.0, 0.03)


func _scene_bounty() -> void:
	var fall: float = _part(0.2, 0.5)
	_thread(_at(0.04), _at(0.56), 1.0, 0.03, fall < 1.0)
	_rival(_at(0.66), _unit() * 0.4 * (1.0 - fall))
	_pay(_at(0.66, 0.6), 90 if _with else 45, _part(0.5, 1.0))


func _scene_creep() -> void:
	var push: float = _t * (0.42 if _with else 0.0)
	_rival(_at(0.78), _unit() * 0.44)
	for knot: int in 5:
		_mat(_at(0.08 + 0.12 * float(knot) + push * float(knot) * 0.2), _unit() * 0.38)


func _scene_join() -> void:
	var hit: bool = _t > 0.45
	_thread(_at(0.04), _at(0.62), _part(0.0, 0.45), 0.04, not hit)
	if not hit:
		_rival(_at(0.66), _unit() * 0.42)
	elif _with:
		_mat(_at(0.66), _unit() * 0.42, Palette.SYMBIONT.lerp(_life, _part(0.5, 0.9)))
		for arm: int in 5:
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 5.0) * _unit()
			_thread(_at(0.66), _at(0.66) + out * Vector2(0.9, 0.46), _part(0.5, 1.0))


func _antibiotic(at: Vector2, radius: float) -> void:
	_disc(at, radius, Color(Palette.ANTIBIOTIC.darkened(0.55), 0.85))
	for ring: int in 3:
		draw_arc(
			at,
			radius * (0.4 + 0.3 * float(ring)),
			0.0,
			TAU,
			32,
			Color(Palette.ANTIBIOTIC, 0.6),
			2.0,
			true
		)


func _scene_disc() -> void:
	_antibiotic(_at(0.55), _unit() * 0.42 * (1.0 - (0.75 * _part(0.4, 1.0) if _with else 0.0)))
	_thread(
		_at(0.03),
		_at(0.95 if _with else 0.42),
		_part(0.0, 0.95 if _with else 0.4),
		0.0,
		_with or _t < 0.4
	)
	if not _with and _t > 0.4:
		draw_arc(
			_at(0.42),
			_unit() * 0.2 * _part(0.4, 0.7),
			0.0,
			TAU,
			24,
			Color(1, 1, 1, 1.0 - _part(0.4, 0.7)),
			3.0,
			true
		)


func _scene_tank() -> void:
	var long: float = 3.6 if _with else 1.9
	var at: Vector2 = _at(0.02, 0.25) + Vector2(_unit() * long * 0.5, 0.0)
	_vial(at, 1.0 - _t * (0.53 if _with else 1.0), Palette.ACCENT, long)
	_thread(_at(0.03, 0.78), _at(0.95, 0.78), _t if _with else minf(_t, 0.55))
	if _with or _t < 0.55:
		_hand(_at(minf(_t + 0.06, 0.97), 0.78))


func _scene_pull() -> void:
	var goal: Vector2 = _at(0.86, 0.2)
	_hand(goal)
	for index: int in 3:
		var from: Vector2 = _at(0.04, 0.3 + 0.28 * float(index))
		var to: Vector2 = goal if _with else _at(0.7, 0.42 + 0.22 * float(index))
		_thread(from, to, _t * (1.0 if _with else 0.8), -0.12 if _with else -0.03)


func _scene_refill() -> void:
	_vial(_at(0.5, 0.5), _t * (1.0 if _with else 0.42), Palette.ACCENT, 3.4)
	for bubble: int in 6 if _with else 2:
		var share: float = fposmod(_time * 0.9 + float(bubble) * 0.21, 1.0)
		_disc(_at(0.2 + 0.1 * float(bubble), 1.0 - share * 0.5), 4.0, Palette.ACCENT_BRIGHT)


func _scene_surge() -> void:
	_thread(_at(0.02), _at(0.45), 1.0, 0.0, false)
	_blade(_at(0.2, 0.02), _at(0.26, 0.98), _part(0.08, 0.3))
	var run: float = _part(0.32, 0.95 if _with else 0.62)
	for index: int in 5 if _with else 3:
		var spread: float = float(index) / (4.0 if _with else 2.0)
		_thread(_at(0.45), _at(0.95 if _with else 0.68, 0.08 + 0.84 * spread), run, 0.0, run > 0.0)


func _scene_surge_eat() -> void:
	var bite: bool = _t > 0.32
	_thread(_at(0.02), _at(0.36), _part(0.0, 0.32), 0.0, not bite)
	if not bite:
		_food(_at(0.4), 1.3)
		return
	_pay(_at(0.4, 0.4), 7 if _with else 10, _part(0.32, 0.8))
	if _with:
		for index: int in 5:
			_thread(_at(0.4), _at(0.95, 0.08 + 0.21 * float(index)), _part(0.34, 0.9))


func _scene_wide_cut() -> void:
	var wide: float = 2.6 if _with else 1.0
	for index: int in 3:
		_thread(
			_at(0.03, 0.2 + 0.3 * float(index)),
			_at(0.95, 0.2 + 0.3 * float(index)),
			1.0,
			0.0,
			false
		)
	_blade(_at(0.42, 0.0), _at(0.5, 1.0), _part(0.1, 0.4), wide)
	if _t > 0.4:
		var gap: float = _lane.size.x * 0.045 * wide
		draw_rect(
			Rect2(_at(0.46).x - gap, _lane.position.y, gap * 2.0, _unit()),
			Palette.agar(page).darkened(0.35)
		)
		for index: int in 3:
			_halo(
				_at(0.95, 0.2 + 0.3 * float(index)),
				_unit() * 0.12 * (1.3 if _with else 0.8),
				Palette.nutrient()
			)


func _scene_clock() -> void:
	_clock(_at(0.14), 1.0 - _t * (0.7 if _with else 1.0))
	_thread(_at(0.3), _at(0.97 if _with else 0.68), _t, 0.04)


func _scene_mortar() -> void:
	_mat(_at(0.1), _unit() * 0.32)
	var hit: float = _part(0.15, 0.6)
	if not _with:
		_rival(_at(0.76), _unit() * 0.34)
		for index: int in 3:
			_spore(_at(0.1), _at(0.4 + 0.08 * float(index), 0.15 + 0.35 * float(index)), hit, 0.1)
		return
	if hit < 1.0:
		_rival(_at(0.76), _unit() * 0.34)
		var at: Vector2 = (
			_at(0.1).lerp(_at(0.76), hit) - Vector2(0.0, sin(hit * PI) * _unit() * 0.25)
		)
		_halo(at, _unit() * 0.12, Palette.SPORE)
		_disc(at, _unit() * 0.12, Palette.SPORE)
	else:
		_mat(_at(0.76), _unit() * 0.42)
		draw_arc(
			_at(0.76),
			_unit() * (0.4 + 0.5 * _part(0.6, 0.9)),
			0.0,
			TAU,
			40,
			Color(1, 1, 1, 1.0 - _part(0.6, 0.9)),
			5.0,
			true
		)
