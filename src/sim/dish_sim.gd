class_name DishSim
extends RefCounted
## One run on one dish. Hyphal tips walk, branch and lay mycelium; a slower mat thickens
## behind them; the player steers, prunes and bursts. Deterministic: same seed, same
## inputs on the same ticks, same result.

enum Phase { READY, RUNNING, ENDED }

const TICKS_PER_SECOND: int = 30
const MAX_TIPS: int = 360
const START_TIPS: int = 7
const MAX_COMBO_MULT: float = 3.0
const COVER_CELLS_PER_BIOMASS: int = 160
const BURST_DENSITY: float = 0.5
const CONSUME_BONUS: float = 150.0

var grid: DishGrid = DishGrid.new()
var events: SimEvents = SimEvents.new()
var params: RunParams
var spec: DishSpec
var content: DishContent
var threats: DishThreats
## The rule and the enemy of this dish. chamber is a shortcut to its lamp.
var hazards: DishHazards
var chamber: UvChamber
## The mat behind the tips.
var mat: MatSpread = MatSpread.new()
var pruner: Pruner
## Share of its growth the colony has on this ground, 1 on a gel it is used to.
var vitality: float = 1.0
var veins: VeinTree

var phase: Phase = Phase.READY
## Where the first spore landed.
var origin: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
var ticks: int = 0
var ticks_left: int = 0
var biomass: float = 0.0
var energy: float = 0.0
var consumed: bool = false
var chain: int = 0
var best_chain: int = 0
var nutrients_eaten: int = 0
var colonies_killed: int = 0
var cells_pruned: int = 0
var bursts: int = 0
var peak_cells: int = 0
var nodes_left: int = 0
var burst_ready_tick: int = 0

var tip_count: int = 0
var tip_x: PackedFloat32Array = PackedFloat32Array()
var tip_y: PackedFloat32Array = PackedFloat32Array()
var tip_dir: PackedFloat32Array = PackedFloat32Array()
var tip_life: PackedFloat32Array = PackedFloat32Array()
var tip_work: PackedFloat32Array = PackedFloat32Array()

var spores: SporeCloud = SporeCloud.new()
var node_alive: PackedByteArray = PackedByteArray()

var _rng: SimRng
var _steering: bool = false
var _steer_x: float = 0.0
var _steer_y: float = 0.0
var _chain_until: int = -1
var _food: ChainReaction


func _init(run_spec: DishSpec, run_params: RunParams, rng: SimRng) -> void:
	spec = run_spec
	params = run_params
	_rng = rng
	ticks_left = params.run_ticks
	energy = params.energy_max
	tip_x.resize(MAX_TIPS)
	tip_y.resize(MAX_TIPS)
	tip_dir.resize(MAX_TIPS)
	tip_life.resize(MAX_TIPS)
	tip_work.resize(MAX_TIPS)
	if spec.strange_ground < 1.0:
		var used: float = 0.0
		if spec.dish < params.adapted.size():
			used = params.adapted[spec.dish]
		vitality = lerpf(spec.strange_ground, 1.0, used * used)
		params = params.weakened(vitality)
	content = DishLayout.build(spec, params.extra_nutrients, rng)
	threats = DishThreats.new(grid, spec, rng, events)
	threats.place(content)
	hazards = DishHazards.new(grid, spec, params, content, rng, events)
	chamber = hazards.chamber
	pruner = Pruner.new(grid, params.prune_feed, params.surge_length, params.blade)
	veins = VeinTree.new(grid)
	_food = ChainReaction.new(content)
	node_alive.resize(content.node_count())
	nodes_left = content.node_count()
	for node: int in content.node_count():
		node_alive[node] = 1
		var cells: PackedInt32Array = grid.cells_in_circle(
			content.node_x[node],
			content.node_y[node],
			content.node_radius[node] + params.catch_reach
		)
		for cell: int in cells:
			grid.node_at[cell] = node + 1


## Starts the run by dropping the first spore. False when the spot is not bare agar.
func drop_spore(x: float, y: float) -> bool:
	if phase != Phase.READY or not can_drop(x, y):
		return false
	phase = Phase.RUNNING
	origin = Vector2(x, y)
	_seed_colony(x, y, START_TIPS, params.tip_life)
	events.add(SimEvents.Kind.DROP, x, y)
	if params.rule_twin:
		var twin_x: float = DishGrid.CENTER * 2.0 - x
		var twin_y: float = DishGrid.CENTER * 2.0 - y
		if can_drop(twin_x, twin_y) and Vector2(x, y).distance_to(Vector2(twin_x, twin_y)) > 12.0:
			_seed_colony(twin_x, twin_y, START_TIPS, params.tip_life)
			events.add(SimEvents.Kind.DROP, twin_x, twin_y)
	return true


func can_drop(x: float, y: float) -> bool:
	return DishGrid.inside_dish(x, y) and grid.kind[DishGrid.index_of(x, y)] == DishGrid.EMPTY


## While active, tips near the point bend toward it. Costs energy every tick.
func set_steer(active: bool, x: float, y: float) -> void:
	_steering = active
	_steer_x = x
	_steer_y = y


func is_steering() -> bool:
	return _steering and energy > 0.0 and phase == Phase.RUNNING


## Cuts mycelium and tips along a line. The cut mass feeds the tips that are left and
## refills energy; sap from old growth breaks out as new tips at the edge and starts a
## surge (see Pruner). Returns the number of cells cut.
func prune(from: Vector2, to: Vector2) -> int:
	if phase != Phase.RUNNING:
		return 0
	hazards.slash(self, from, to)
	var cells: PackedInt32Array = pruner.cells_under(from, to)
	var fresh: float = float(cells.size()) if pruner.is_ready(ticks) else 0.0
	var shoots: int = pruner.bleed(cells, ticks)
	for cell: int in cells:
		_remove_mycelium(cell)
	hazards.virus.seal(cells, ticks)
	var mass: int = cells.size()
	var pool: float = 0.0
	for index: int in range(tip_count - 1, -1, -1):
		var tip: Vector2 = Vector2(tip_x[index], tip_y[index])
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(tip, from, to)
		if tip.distance_to(nearest) <= 2.6 * params.blade:
			pool += tip_life[index]
			_remove_tip(index)
	if mass == 0 and pool <= 0.0:
		return 0
	_feed_tips((pool * 0.8 + fresh * 1.5) * params.prune_feed)
	energy = minf(energy + fresh * params.prune_energy, params.energy_max)
	cells_pruned += mass
	var middle: Vector2 = (from + to) * 0.5
	events.add(SimEvents.Kind.PRUNE, middle.x, middle.y, float(mass))
	if shoots > 0:
		events.add(SimEvents.Kind.SURGE, middle.x, middle.y, float(shoots))
		for shoot: int in shoots:
			var at: Vector2 = _tip_at_edge(params.tip_life, params.max_tips * 2)
			if at != Vector2.ZERO:
				events.add(SimEvents.Kind.SHOOT, middle.x, middle.y, 0.0, at.x, at.y)
	return mass


func _feed_tips(feed: float) -> void:
	for tip: int in tip_count:
		tip_life[tip] = minf(
			tip_life[tip] + feed / float(tip_count), maxf(tip_life[tip], params.tip_life * 1.6)
		)


## Pushes a fresh tip out of the growing edge onto bare agar. Returns where, ZERO when
## there is no edge or no room for a tip.
func _tip_at_edge(life: float, cap: int) -> Vector2:
	var edge: Vector2i = pruner.find_edge(mat.front)
	if edge.x < 0:
		return Vector2.ZERO
	var at: Vector2 = DishGrid.cell_center(edge.x)
	var dir: float = (DishGrid.cell_center(edge.y) - at).angle()
	return at if _spawn_tip(at.x, at.y, dir, life, cap) else Vector2.ZERO


func can_burst(x: float, y: float) -> bool:
	if phase != Phase.RUNNING or ticks < burst_ready_tick:
		return false
	var cells: PackedInt32Array = grid.cells_in_circle(x, y, params.burst_radius)
	if cells.is_empty():
		return false
	var dense: int = grid.count_kind_in_circle(x, y, params.burst_radius, DishGrid.MYCELIUM)
	return float(dense) >= float(cells.size()) * BURST_DENSITY


## Sacrifices a dense patch for spores that fly out and seed new colonies.
func burst(x: float, y: float) -> bool:
	if not can_burst(x, y):
		return false
	var mass: int = 0
	var count: int = params.burst_spores + hazards.blast(self, x, y)
	for cell: int in grid.cells_in_circle(x, y, params.burst_radius):
		if grid.kind[cell] == DishGrid.MYCELIUM and not _rng.chance(params.burst_keep):
			_remove_mycelium(cell)
			mass += 1
	var reach: float = params.burst_range * params.burst_reach
	if params.rule_mortar:
		# The whole patch becomes one spore; the ones on top fly as usual.
		var aim: Vector2 = hazards.mortar_target(self, x, y, reach)
		spores.launch_at(Vector2(x, y), aim, true)
		count -= params.burst_spores - 1
	var base_angle: float = _rng.range_float(0.0, TAU)
	for spore: int in count:
		var angle: float = base_angle + TAU * float(spore) / float(count)
		angle += _rng.range_float(-0.3, 0.3)
		throw_spore(Vector2(x, y), angle, reach * _rng.range_float(0.6, 1.0))
	burst_ready_tick = ticks + params.burst_cooldown
	bursts += 1
	events.add(SimEvents.Kind.BURST, x, y, float(mass))
	return true


## Ends the run now (the player gave up the rest of the clock).
func finish_now() -> void:
	if phase == Phase.RUNNING:
		_end()


func step() -> void:
	if phase != Phase.RUNNING:
		return
	ticks += 1
	ticks_left -= 1
	grid.now = ticks
	if _steering and energy > 0.0:
		energy = maxf(energy - params.steer_cost, 0.0)
	else:
		energy = minf(energy + params.energy_regen, params.energy_max)
	_step_tips()
	mat.step(self, _rng)
	pruner.step()
	veins.step(origin)
	threats.step(chamber, params.rule_toxin, params.bite_share)
	hazards.step(self)
	_step_spores()
	_food.fire(self)
	if chain > 0 and ticks > _chain_until:
		chain = 0
	if tip_count < 2 and ticks % 10 == 0:
		# A spent colony never dies out: it keeps pushing weak tips out of its edge.
		_tip_at_edge(params.tip_life * 0.5, MAX_TIPS)
	if grid.mycelium_cells == 0 and ticks % 30 == 0:
		_start_over()
	if grid.mycelium_cells > peak_cells:
		@warning_ignore("integer_division")
		var paid: int = peak_cells / COVER_CELLS_PER_BIOMASS
		peak_cells = grid.mycelium_cells
		@warning_ignore("integer_division")
		biomass += float(peak_cells / COVER_CELLS_PER_BIOMASS - paid)
	if grid.coverage() >= spec.goal:
		consumed = true
		biomass += CONSUME_BONUS * float(spec.dish + 1)
		events.add(SimEvents.Kind.CONSUMED, DishGrid.CENTER, DishGrid.CENTER)
		_end()
	elif ticks_left <= 0:
		events.add(SimEvents.Kind.TIME_UP, DishGrid.CENTER, DishGrid.CENTER)
		_end()


## Biomass the run pays out, whole units.
func earned() -> int:
	return int(biomass)


func seconds_left() -> float:
	return float(maxi(ticks_left, 0)) / float(TICKS_PER_SECOND)


func burst_cooldown_left() -> float:
	return clampf(float(burst_ready_tick - ticks) / float(maxi(params.burst_cooldown, 1)), 0.0, 1.0)


## Stable fingerprint of the whole state, for determinism tests.
func checksum() -> int:
	return hash([grid.kind, tip_count, int(biomass * 100.0), ticks, grid.mycelium_cells])


func _end() -> void:
	phase = Phase.ENDED
	_steering = false


## Everything was lost to the enemy of the dish: one spore survived somewhere.
func _start_over() -> void:
	for attempt: int in 30:
		var out: float = float(attempt) * 2.0
		var spot: Vector2 = origin + Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU)) * out
		if can_drop(spot.x, spot.y):
			_seed_colony(spot.x, spot.y, START_TIPS, params.tip_life)
			events.add(SimEvents.Kind.DROP, spot.x, spot.y)
			return


func gain_energy(amount: float) -> void:
	energy = minf(energy + amount, params.energy_max)


## A spore on its way. The current of the dish carries it off its line.
func throw_spore(from: Vector2, angle: float, distance: float) -> void:
	if hazards.stream.is_active():
		var aim: Vector2 = from + Vector2.RIGHT.rotated(angle) * distance
		spores.launch_at(from, hazards.stream.carry(from, aim), false)
		return
	spores.launch(from.x, from.y, angle, distance)


func _seed_colony(x: float, y: float, tips: int, life: float) -> void:
	grow(DishGrid.index_of(x, y))
	var base_angle: float = _rng.range_float(0.0, TAU)
	for tip: int in tips:
		_spawn_tip(x, y, base_angle + TAU * float(tip) / float(tips), life, MAX_TIPS)


func _spawn_tip(x: float, y: float, dir: float, life: float, cap: int) -> bool:
	if tip_count >= mini(cap, MAX_TIPS):
		return false
	tip_x[tip_count] = x
	tip_y[tip_count] = y
	tip_dir[tip_count] = dir
	tip_life[tip_count] = life
	tip_work[tip_count] = 0.0
	tip_count += 1
	return true


func _remove_tip(index: int) -> void:
	tip_count -= 1
	tip_x[index] = tip_x[tip_count]
	tip_y[index] = tip_y[tip_count]
	tip_dir[index] = tip_dir[tip_count]
	tip_life[index] = tip_life[tip_count]
	tip_work[index] = tip_work[tip_count]


func _step_tips() -> void:
	var steering: bool = _steering and energy > 0.0
	var steer_limit: float = params.steer_radius * params.steer_radius
	var base_speed: float = params.tip_speed
	if pruner.is_surging():
		base_speed *= Pruner.SPEED_BOOST
	if params.rule_fever and hazards.virus.is_running():
		base_speed *= MatSpread.FEVER
	var cold: bool = hazards.frost.is_cold()
	cold = cold and not (params.rule_furnace and pruner.is_surging())
	var streams: bool = hazards.stream.is_active()
	var index: int = 0
	while index < tip_count:
		var x: float = tip_x[index]
		var y: float = tip_y[index]
		var dir: float = tip_dir[index]
		var speed: float = base_speed
		var life: float = tip_life[index] - 1.0
		if steering:
			var dx: float = _steer_x - x
			var dy: float = _steer_y - y
			var distance: float = dx * dx + dy * dy
			if distance < steer_limit and distance > 2.0:
				var turn: float = angle_difference(dir, atan2(dy, dx))
				dir += clampf(turn, -params.steer_turn, params.steer_turn)
				speed *= params.steer_boost
				# Pulled tips hardly tire, that is what the energy buys.
				life += 0.7
		elif params.rule_chemotaxis and (index + ticks) % 3 == 0:
			dir = _food.bend(node_alive, x, y, dir)
		dir += _rng.range_float(-params.wander, params.wander)
		if chamber.lit(x, y):
			life -= 2.0 * (1.0 - params.uv_resist)
		elif params.rule_dark:
			speed *= 1.5
		if cold:
			speed *= hazards.frost.pace(x, y)
		var next_x: float = x + cos(dir) * speed
		var next_y: float = y + sin(dir) * speed
		if streams:
			var push: Vector2 = hazards.stream.at(x, y)
			var along: float = maxf(cos(dir) * push.x + sin(dir) * push.y, 0.0)
			next_x += push.x * params.drift + cos(dir) * along * params.slipstream
			next_y += push.y * params.drift + sin(dir) * along * params.slipstream
		if not DishGrid.inside_dish(next_x, next_y):
			# The glass wall turns the tip back toward the middle.
			dir = atan2(DishGrid.CENTER - y, DishGrid.CENTER - x) + _rng.range_float(-1.1, 1.1)
			tip_dir[index] = dir
			tip_life[index] = life - 1.0
			index += 1
			continue
		var cell: int = DishGrid.index_of(next_x, next_y)
		var from: int = DishGrid.index_of(x, y)
		if cell != from:
			var cell_kind: int = grid.kind[cell]
			if cell_kind == DishGrid.EMPTY:
				grow(cell, from)
				if tip_count < params.max_tips and _rng.chance(params.branch_chance):
					_branch(index, next_x, next_y, dir, life)
					life = tip_life[index]
			elif cell_kind == DishGrid.SCAB:
				# A closed cut: the tip has to look for another way.
				tip_dir[index] = dir + _rng.range_float(1.8, 4.4)
				tip_life[index] = life
				index += 1
				continue
			elif cell_kind != DishGrid.MYCELIUM and cell_kind != DishGrid.WALL:
				if cell_kind == DishGrid.ANTIBIOTIC and not params.rule_resist:
					events.add(SimEvents.Kind.FIZZ, next_x, next_y)
					_remove_tip(index)
					continue
				tip_work[index] += params.attack_power
				if tip_work[index] < threats.toughness(cell):
					# Still chewing: stay in place.
					tip_dir[index] = dir
					tip_life[index] = life
					if life <= 0.0:
						_tip_spent(index)
					else:
						index += 1
					continue
				tip_work[index] = 0.0
				take_cell(cell, from)
		if life <= 0.0:
			tip_x[index] = next_x
			tip_y[index] = next_y
			tip_dir[index] = dir
			_tip_spent(index)
			continue
		tip_x[index] = next_x
		tip_y[index] = next_y
		tip_dir[index] = dir
		tip_life[index] = life
		index += 1


func _branch(index: int, x: float, y: float, dir: float, life: float) -> void:
	var side: float = 1.0 if _rng.chance(0.5) else -1.0
	var child_life: float = life * params.branch_life_share
	var child_dir: float = dir + side * params.branch_angle
	if _spawn_tip(x, y, child_dir, child_life, params.max_tips):
		tip_life[index] = maxf(life * (0.5 + params.branch_life_share * 0.5), 1.0)


## A tip ran out of life. With the jumping rule it may fling a spore ahead.
func _tip_spent(index: int) -> void:
	if params.rule_jump and _rng.chance(0.4):
		var x: float = tip_x[index]
		var y: float = tip_y[index]
		throw_spore(
			Vector2(x, y), tip_dir[index] + _rng.range_float(-0.4, 0.4), _rng.range_float(9.0, 16.0)
		)
		events.add(SimEvents.Kind.JUMP, x, y)
	_remove_tip(index)


## Lays mycelium on a bare cell and feeds on a nutrient node if one is there.
func grow(cell: int, from: int = -1, symbiont: bool = false) -> void:
	grid.set_mycelium(cell, 0, ticks, symbiont, from)
	mat.front.push(cell)
	var node: int = grid.node_at[cell] - 1
	if node >= 0 and node_alive[node] != 0 and chamber.is_open(node, ticks):
		eat_node(node, cell)


func _remove_mycelium(cell: int) -> void:
	hazards.virus.forget(cell)
	grid.clear(cell)
	_wake_around(cell)


func _wake_around(cell: int) -> void:
	for offset: int in DishGrid.NEIGHBORS:
		if grid.kind[cell + offset] == DishGrid.MYCELIUM:
			mat.front.push(cell + offset)


## Takes over a rival or antibiotic cell. A rival core takes the whole colony with it.
func take_cell(cell: int, from: int = -1) -> void:
	var colony_id: int = grid.colony[cell]
	var was_core: bool = grid.kind[cell] == DishGrid.RIVAL and threats.is_core(cell)
	if colony_id > 0:
		threats.cell_taken(colony_id)
		biomass += DishThreats.RIVAL_FOOD * params.bounty_mult
		gain_energy(params.rival_energy)
	elif grid.kind[cell] == DishGrid.ANTIBIOTIC:
		biomass += DishThreats.DISC_FOOD
	elif grid.kind[cell] == DishGrid.ICE:
		hazards.frost.cell_taken()
	grow(cell, from, params.rule_symbiosis and colony_id > 0)
	if was_core:
		_kill_colony(colony_id)


func _kill_colony(colony_id: int) -> void:
	var size: int = threats.colony_cells(colony_id)
	var core: Vector2 = threats.core_position(colony_id)
	var changed: PackedInt32Array = threats.kill_colony(colony_id, params.rule_symbiosis, ticks)
	for cell: int in changed:
		if params.rule_symbiosis:
			mat.front.push(cell)
		else:
			_wake_around(cell)
	if params.rule_symbiosis:
		_seed_colony(core.x, core.y, DishThreats.SYMBIONT_TIPS, params.tip_life)
	var gain: float = (25.0 + float(size) * 0.04) * params.bounty_mult
	biomass += gain
	colonies_killed += 1
	energy = minf(energy + 25.0, params.energy_max)
	for tip: int in tip_count:
		tip_life[tip] = maxf(tip_life[tip], params.tip_life * 0.7)
	events.add(SimEvents.Kind.COLONY_DEAD, core.x, core.y, gain, float(changed.size()))


## Food is eaten: it pays, feeds the chain and sprouts new growth.
func eat_node(node: int, from: int) -> void:
	node_alive[node] = 0
	nodes_left -= 1
	nutrients_eaten += 1
	chain = chain + 1 if ticks <= _chain_until else 1
	_chain_until = ticks + params.combo_window
	best_chain = maxi(best_chain, chain)
	var mult: float = minf(1.0 + params.combo_step * float(chain - 1), MAX_COMBO_MULT)
	var gain: float = content.node_value[node] * params.nutrient_mult * mult
	if content.node_bloom[node] != 0:
		gain *= params.bloom_mult
	biomass += gain
	energy = minf(energy + params.food_energy, params.energy_max)
	var x: float = content.node_x[node]
	var y: float = content.node_y[node]
	for cell: int in grid.cells_in_circle(x, y, content.node_radius[node] + params.sprout_patch):
		if grid.kind[cell] == DishGrid.EMPTY:
			grid.set_mycelium(cell, 0, ticks, false, from)
			mat.front.push(cell)
	grid.add_scar(x, y, content.node_radius[node])
	var base_angle: float = _rng.range_float(0.0, TAU)
	for sprout: int in params.nutrient_sprouts:
		var angle: float = (
			base_angle + TAU * float(sprout) / float(maxi(params.nutrient_sprouts, 1))
		)
		_spawn_tip(x, y, angle, params.tip_life, params.max_tips * 2)
	events.add(SimEvents.Kind.NUTRIENT, x, y, gain, float(chain), content.node_radius[node])
	pruner.feed_rush(params.food_surge)
	if params.rule_chain:
		_food.queue_from(node, node_alive, ticks)


func _step_spores() -> void:
	var landed: PackedVector2Array = spores.step()
	for index: int in landed.size():
		_land_spore(landed[index], spores.landed_heavy[index] != 0)


func _land_spore(target: Vector2, heavy: bool) -> void:
	var cell: int = DishGrid.index_of(target.x, target.y)
	if grid.kind[cell] == DishGrid.WALL:
		return
	if grid.kind[cell] == DishGrid.ANTIBIOTIC and not params.rule_resist and not heavy:
		events.add(SimEvents.Kind.FIZZ, target.x, target.y)
		return
	var patch: float = DishHazards.MORTAR_PATCH if heavy else params.spore_patch
	# A spore roots as a small patch and burns the same hole into hostile ground.
	for hit: int in grid.cells_in_circle(target.x, target.y, patch):
		var hit_kind: int = grid.kind[hit]
		if hit_kind == DishGrid.EMPTY:
			grow(hit)
		elif hit_kind == DishGrid.RIVAL and not threats.is_core(hit):
			take_cell(hit)
		elif hit_kind == DishGrid.ANTIBIOTIC and (params.rule_resist or heavy):
			take_cell(hit)
		elif hit_kind == DishGrid.ICE:
			take_cell(hit)
	hazards.slash(self, target, target)
	var base_angle: float = _rng.range_float(0.0, TAU)
	var life: float = params.tip_life * params.spore_tip_life
	var tips: int = 6 if heavy else 3
	for tip: int in tips:
		var angle: float = base_angle + TAU * float(tip) / float(tips)
		_spawn_tip(target.x, target.y, angle, life, params.max_tips * 2)
	var kind: SimEvents.Kind = SimEvents.Kind.MORTAR if heavy else SimEvents.Kind.SPORE_LAND
	events.add(kind, target.x, target.y, 0.0, patch)
