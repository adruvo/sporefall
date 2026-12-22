class_name MovieHazards
extends MovieGrowth
## Scenes of MutationMovie for the later dishes: light, cold, current, virus and machines.


func _scene_wall() -> void:
	var bitten: float = _t * (0.1 if _with else 0.55)
	for knot: int in 4:
		_mat(_at(0.08 + 0.13 * float(knot)), _unit() * 0.4 * (1.0 - bitten * float(knot) * 0.32))
	_rival(_at(0.84 - bitten * 0.4), _unit() * 0.36)
	if _with:
		draw_arc(_at(0.38), _unit() * 0.5, -1.1, 1.1, 24, Color.WHITE, 5.0, true)


func _scene_beam() -> void:
	var at: float = lerpf(-0.1, 1.1, _t)
	for knot: int in 9:
		var x: float = 0.06 + 0.11 * float(knot)
		var burnt: float = 0.0
		if at > x:
			burnt = 0.35 if _with else 0.92
		if sealed:
			burnt = minf(burnt, 0.75)
		_mat(_at(x), _unit() * 0.38 * (1.0 - burnt))
	_beam(at, 0.16)


func _scene_night_run() -> void:
	_beam(0.86, 0.2)
	_thread(_at(0.03), _at(0.74), _t * (1.0 if _with else 0.6), 0.04)
	_thread(_at(0.03, 0.8), _at(0.74, 0.8), _t * (0.95 if _with else 0.55), 0.02)


func _scene_bloom() -> void:
	var at: float = lerpf(-0.1, 0.8, _part(0.0, 0.55))
	_beam(at, 0.14)
	var stay: float = 0.95 if _with else 0.52
	var open: float = _part(0.28, 0.34) * (1.0 - _part(stay, stay + 0.05))
	_flower(_at(0.45), open)
	_thread(_at(0.98), _at(0.52), _part(0.3, 0.85), 0.0)
	if _with and _t > 0.85:
		_pay(_at(0.45), 40, _part(0.85, 1.0))


func _scene_bloom_pay() -> void:
	_beam(0.45, 0.24)
	var eaten: bool = _t > 0.5
	if not eaten:
		_flower(_at(0.45), 1.0)
	_thread(_at(0.02), _at(0.4), _part(0.0, 0.5))
	if eaten:
		_pay(_at(0.5), 64 if _with else 40, _part(0.5, 1.0))


func _scene_photo() -> void:
	_mat(_at(0.24), _unit() * 0.42)
	_beam(0.24, 0.22)
	_vial(_at(0.72), 0.2 + (_t * 0.8 if _with else 0.0), Palette.ACCENT, 1.8)
	if _with:
		for spark: int in 4:
			var share: float = fposmod(_time * 0.9 + float(spark) * 0.25, 1.0)
			_disc(_at(lerpf(0.3, 0.6, share), 0.5 - 0.3 * sin(share * PI)), 5.0, Palette.nutrient())


func _scene_ash() -> void:
	var gone: float = _part(0.15, 0.4)
	_mat(_at(0.2), _unit() * 0.4 * (1.0 - gone), Palette.LAMP if gone > 0.3 else Color.TRANSPARENT)
	_beam(0.2, 0.2)
	if _with:
		_spore(_at(0.2), _at(0.72, 0.4), _part(0.35, 0.7) + _part(0.7, 1.0), 0.2)


func _scene_shade() -> void:
	draw_rect(Rect2(_lane.position, _lane.size), Color(Palette.LAMP, 0.35))
	var wide: float = 0.42 if _with else 0.16
	var top: Vector2 = _at(0.5, 0.2)
	draw_colored_polygon(
		PackedVector2Array(
			[top - Vector2(30, 0), top + Vector2(30, 0), _at(0.5 + wide, 1.0), _at(0.5 - wide, 1.0)]
		),
		Palette.agar(page).darkened(0.55)
	)
	draw_line(top - Vector2(38.0, 0.0), top + Vector2(38.0, 0.0), Palette.glass(page), 8.0, true)
	for knot: int in 5 if _with else 2:
		var x: float = 0.5 + (float(knot) - (2.0 if _with else 0.5)) * 0.12
		_mat(_at(x, 0.78), _unit() * 0.2 * minf(_t * 1.6, 1.0))


func _scene_narrow() -> void:
	_beam(0.5 + 0.2 * sin(_time * TAU / LOOP), 0.16 if _with else 0.36)
	_mat(_at(0.08), _unit() * 0.36)
	_mat(_at(0.92), _unit() * 0.36)


func _scene_flash() -> void:
	_mat(_at(0.24), _unit() * 0.42)
	var hit: float = _part(0.35, 0.6)
	if _t < 0.35:
		draw_arc(
			_at(0.24),
			_unit() * lerpf(0.7, 0.4, _t / 0.35),
			0.0,
			TAU,
			40,
			Palette.negative(),
			4.0,
			true
		)
	elif hit < 1.0:
		_disc(_at(0.24), _unit() * 0.5, Color(1.0, 1.0, 1.0, 1.0 - hit))
	_vial(_at(0.74, 0.3), 1.0 if _with and _t > 0.4 else 0.2, Palette.ACCENT, 1.7)
	if _with:
		for index: int in 3:
			_thread(
				_at(0.36), _at(0.95, 0.55 + 0.17 * float(index)), _part(0.45, 0.9), 0.0, _t > 0.45
			)


func _scene_cold_run() -> void:
	draw_rect(Rect2(_lane.position, _lane.size), Color(Palette.ICE, 0.12))
	for flake: int in 7:
		var x: float = fposmod(float(flake) * 0.37, 1.0)
		var y: float = fposmod(float(flake) * 0.23 + _time * 0.12, 1.0)
		_disc(_at(x, y), 3.5, Color(Palette.ICE, 0.7))
	_thread(_at(0.03), _at(0.96), _t * (0.95 if _with else 0.36), 0.04)


func _scene_coil() -> void:
	var reach: float = 0.95 if _with else 0.55
	for ring: int in 4:
		_disc(_at(0.5), _unit() * reach * (1.0 - 0.2 * float(ring)), Color(Palette.HEAT, 0.14))
	draw_arc(_at(0.5), _unit() * reach, 0.0, TAU, 64, Palette.HEAT, 4.0, true)
	for arm: int in 6:
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(arm) / 6.0 + 0.2) * _unit() * reach
		_thread(_at(0.5), _at(0.5) + out * Vector2(0.95, 0.45), _t)


func _scene_ice() -> void:
	_mat(_at(0.12), _unit() * 0.34)
	var wave: float = _part(0.2, 0.55)
	var reach: float = 0.9 if _with else 0.42
	if wave > 0.0 and wave < 1.0:
		draw_arc(
			_at(0.12),
			_lane.size.x * reach * wave,
			-0.5,
			0.5,
			24,
			Color(Palette.SPORE, 1.0 - wave),
			6.0,
			true
		)
	for index: int in 4:
		var x: float = 0.34 + 0.18 * float(index)
		var broken: bool = x < reach * wave + 0.1 and wave > 0.0
		if not broken:
			_ice(_at(x), _unit() * 0.34)
			continue
		for shard: int in 4:
			var out: Vector2 = Vector2.RIGHT.rotated(float(shard) * 1.6 + x * 9.0)
			_ice(
				_at(x) + out * _unit() * (0.15 + 0.4 * _part(0.4, 0.9)),
				_unit() * 0.1 * (1.0 - _part(0.5, 1.0))
			)


func _scene_melt() -> void:
	for knot: int in 4:
		_mat(_at(0.06 + 0.1 * float(knot)), _unit() * 0.36)
	var melted: float = _t if _with else 0.0
	if _with:
		_halo(_at(0.42), _unit() * 0.3, Palette.HEAT)
	for index: int in 3:
		_ice(
			_at(0.58 + 0.17 * float(index)),
			_unit() * 0.4 * clampf(1.2 - melted * 1.6 + 0.3 * float(index), 0.0, 1.0)
		)


func _scene_bury() -> void:
	for knot: int in 9:
		_mat(_at(0.05 + 0.11 * float(knot)), _unit() * 0.34)
	var front: float = 1.0 - _t * (0.35 if _with else 0.8)
	for index: int in 9:
		var x: float = 1.0 - 0.1 * float(index)
		if x > front:
			_ice(_at(x), _unit() * 0.42)


func _flow() -> void:
	for line: int in 4:
		var y: float = 0.12 + 0.25 * float(line)
		var x: float = fposmod(_time * 0.5 + float(line) * 0.31, 1.2) - 0.1
		draw_line(_at(x - 0.08, y), _at(x + 0.08, y), Color(Palette.glass(page), 0.45), 3.0, true)


func _scene_drift() -> void:
	_flow()
	var push: float = 0.12 if _with else 0.6
	_thread(_at(0.1, 0.98), _at(0.14 + push, 0.04), _t, 0.0)
	_mat(_at(0.1, 0.95), _unit() * 0.2)


func _scene_graze() -> void:
	var bite: float = _t * (0.25 if _with else 0.85)
	for knot: int in 8:
		var x: float = 0.07 + 0.12 * float(knot)
		var near: float = maxf(1.0 - absf(x - 0.55) * 3.2, 0.0)
		_mat(_at(x, 0.66), _unit() * 0.32 * (1.0 - bite * near))
	_swimmer(_at(lerpf(0.98, 0.58, _part(0.0, 0.3)), 0.36), PI - 0.5)
	if sealed:
		_swimmer(_at(lerpf(0.0, 0.42, _part(0.0, 0.45)), 0.3), 0.6)


func _scene_catch() -> void:
	_flow()
	for knot: int in 3:
		_mat(_at(0.44 + 0.06 * float(knot), 0.86), _unit() * 0.26)
	var x: float = _t * 1.05
	if _with and _t > 0.45:
		_food(
			_at(lerpf(0.47, 0.5, _part(0.45, 0.6)), lerpf(0.36, 0.62, _part(0.45, 0.6))),
			1.2 * (1.0 - _part(0.65, 0.8))
		)
		_pay(_at(0.54, 0.5), 10, _part(0.7, 1.0))
	else:
		_food(_at(x, 0.36), 1.2)


func _scene_ride() -> void:
	_flow()
	_mat(_at(0.05), _unit() * 0.2)
	_thread(_at(0.06, 0.4), _at(0.97, 0.4), _t * (1.0 if _with else 0.5))
	_thread(_at(0.06, 0.7), _at(0.97, 0.7), _t * (0.92 if _with else 0.46))


func _scene_barbs() -> void:
	var cut: float = _part(0.1, 0.35)
	_blade(_at(0.36, 0.05), _at(0.48, 0.95), cut)
	_swimmer(_at(0.42), 0.0, cut < 0.6)
	if cut >= 0.6 and _t < 0.55:
		for spark: int in 7:
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(spark) / 7.0)
			_disc(_at(0.42) + out * _unit() * _part(0.25, 0.55) * 0.5, 4.0, Palette.rival())
	if _with:
		_spore(_at(0.42), _at(0.14, 0.5), _part(0.3, 0.65) + _part(0.65, 1.0))
		_spore(_at(0.42), _at(0.8, 0.5), _part(0.3, 0.65) + _part(0.65, 1.0))


func _infected(front: float, wall: float = 2.0) -> void:
	for knot: int in 9:
		var x: float = 0.06 + 0.11 * float(knot)
		var sick: bool = x < front and x < wall
		var dead: float = clampf((front - x - 0.3) * 4.0, 0.0, 0.8) if sick else 0.0
		_mat(_at(x), _unit() * 0.34 * (1.0 - dead), Palette.SICK if sick else Color.TRANSPARENT)


func _scene_virus() -> void:
	_infected(_t * (0.4 if _with else 1.1))
	if _with:
		for wall: int in 8:
			draw_line(
				_at(0.115 + 0.11 * float(wall), 0.1),
				_at(0.115 + 0.11 * float(wall), 0.9),
				Color(1, 1, 1, 0.75),
				3.0,
				true
			)


func _scene_scab() -> void:
	var opens: float = 2.0 if _with else 0.55
	_infected(minf(_t * 1.2, 0.5) if _t < opens else 0.5 + (_t - opens) * 1.2)
	if _t < opens:
		draw_line(_at(0.555, 0.0), _at(0.555, 1.0), Color("7a3b20"), 12.0, true)
		draw_line(_at(0.55, 0.0), _at(0.55, 1.0), Color("c87a4a"), 4.0, true)


func _scene_immune() -> void:
	_infected(_t * 1.1, 0.34 if _with else 2.0)
	if _with:
		draw_arc(_at(0.7), _unit() * 0.46, 0.0, TAU, 40, Color.WHITE, 4.0, true)


func _scene_sick_pay() -> void:
	_infected(0.4)
	if _with:
		for index: int in 3:
			_pay(_at(0.12 + 0.13 * float(index), 0.6), 3, _part(0.15 * float(index), 1.0))
	_vial(_at(0.8, 0.86), 0.25 + (_t * 0.7 if _with else 0.0), Palette.ACCENT, 1.2)


func _scene_fever() -> void:
	_mat(_at(0.08), _unit() * 0.3, Palette.SICK)
	for index: int in 3:
		var y: float = 0.2 + 0.3 * float(index)
		_thread(_at(0.16), _at(0.96, y), _t * (1.0 if _with else 0.6), 0.03)
	if _with:
		_halo(_at(0.08), _unit() * 0.34, Palette.HEAT)


func _scene_socket() -> void:
	var eaten: float = _t * (1.15 if _with else 0.45)
	_thread(_at(0.03), _at(0.62), 1.0, 0.03, false)
	_mat(_at(0.64), _unit() * 0.2)
	_socket(_at(0.76), eaten)


func _scene_socket_time() -> void:
	_socket(_at(0.62), 1.0 if _t > 0.35 else _t / 0.35)
	_thread(_at(0.28), _at(0.52), 1.0, 0.0, false)
	var left: float = 0.6 - 0.35 * _t
	if _with and _t > 0.4:
		left += 0.4 * _part(0.4, 0.55)
	_clock(_at(0.12), left)


func _scene_socket_spores() -> void:
	_socket(_at(0.86), 1.0 if _t > 0.3 else _t / 0.3)
	if _with:
		for index: int in 8:
			var to: Vector2 = _at(
				0.06 + 0.09 * float(index), 0.2 + 0.6 * fposmod(float(index) * 0.618, 1.0)
			)
			_spore(_at(0.86), to, _part(0.32, 0.75) + _part(0.75, 1.0), 0.12)


func _scene_machines() -> void:
	_scene_beam()
	_ice(_at(0.98, 0.9), _unit() * 0.4)
	_ice(_at(0.0, 0.05), _unit() * 0.35)
	_socket(_at(0.5, 0.1), 0.0)
