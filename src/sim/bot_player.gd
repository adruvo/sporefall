class_name BotPlayer
extends RefCounted
## A simple scripted player. It drops the spore near food, pulls growth toward the nearest
## nutrient or rival core and bursts dense patches. Used by the balance test, the autoplay
## playtest and the dish that grows behind the main menu. Not smart on purpose: a human
## should beat it.
##
## The style says which verbs it uses, so the balance test can measure what each is worth.

enum Style {
	## Drops the spore and watches.
	PASSIVE,
	## Pulls and bursts but never cuts.
	NO_PRUNE,
	## Pulls, bursts and prunes old veins.
	ACTIVE,
	## First evening with the game: drops near the middle, pulls until the energy is gone,
	## forgets to pull half of the time, bursts now and then and never cuts.
	NOVICE,
	## Pulls, taps whenever it can and slashes blindly all the time.
	CARELESS,
	## Plays as well as ACTIVE until the dish fights back, then goes on as if nothing had changed.
	HEEDLESS,
	## Three hands that each know one verb and use the others only to answer the last stand:
	## pulls and bursts now and then, cuts and never pulls, bursts all the time and nothing else.
	PULLER,
	CUTTER,
	BURSTER,
	## Pulls and keeps every burst for something that is worth it.
	AIMER,
}

## Old growth a cut has to free before the bot bothers.
const GOOD_CUT: int = 18
const PRUNE_TICKS: int = 45
const CUT_LENGTH: float = 14.0
const RETARGET_TICKS: int = 12
const BURST_TICKS: int = 20
const REST_UNTIL: float = 40.0
const NOVICE_BURST_TICKS: int = 180
const NOVICE_ANSWER_TICKS: int = 40
const SLASH_TICKS: int = 8
## A burst now and then, at a good moment.
const RARE_TICKS: int = 100
## Somebody who aims takes this long between two shots, outside the last stand.
const PATIENT_TICKS: int = 45

## Where the bot is pulling right now, in grid cells. Valid while steering is true.
var target: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
var steering: bool = false

var _rng: SimRng
var _resting: bool = false
var _burst_at: int = 0
var _style: Style = Style.ACTIVE


func _init(rng: SimRng, style: Style = Style.ACTIVE) -> void:
	_rng = rng
	_style = style


## Call once before every sim step.
func act(sim: DishSim) -> void:
	if sim.phase == DishSim.Phase.READY:
		var novice: bool = _style == Style.NOVICE
		var spot: Vector2 = _free_spot(sim) if novice else choose_drop(sim)
		sim.drop_spore(spot.x, spot.y)
		return
	if sim.phase != DishSim.Phase.RUNNING or _style == Style.PASSIVE:
		return
	if sim.ticks % RETARGET_TICKS == 0:
		aim(sim)
	if _style == Style.NOVICE:
		_act_novice(sim)
		return
	var answers: bool = _answers()
	if answers and BotReflexes.answer_with_pull(sim):
		if sim.ticks % BURST_TICKS == 0:
			_try_burst(sim)
		return
	# Rest when the energy is gone and come back once it has built up again.
	if sim.energy < 4.0:
		_resting = true
	elif sim.energy > REST_UNTIL:
		_resting = false
	var pulls: bool = _style not in [Style.CUTTER, Style.BURSTER]
	sim.set_steer(pulls and steering and not _resting, target.x, target.y)
	if sim.ticks % BURST_TICKS == 0 and sim.ticks >= sim.burst_ready_tick:
		_try_burst(sim)
	if answers and sim.ticks % BotReflexes.REACT_TICKS == 0:
		if BotReflexes.answer_with_cut(sim):
			return
	if _answers() and sim.ticks % BotReflexes.REACT_TICKS == 0:
		if not BotReflexes.slash_swimmer(sim) and sim.ticks % BotReflexes.SEVER_TICKS == 0:
			BotReflexes.sever_strain(sim)
	var cuts: bool = _style in [Style.ACTIVE, Style.HEEDLESS, Style.CUTTER]
	if cuts and sim.ticks % PRUNE_TICKS == 0 and not sim.pruner.is_surging():
		var cut: PackedVector2Array = find_cut(sim)
		if cut.size() == 2:
			sim.prune(cut[0], cut[1])
	if _style == Style.CARELESS and sim.ticks % SLASH_TICKS == 0 and sim.ticks > 60:
		var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		middle += (
			Vector2.RIGHT.rotated(_rng.range_float(0.0, TAU))
			* sqrt(_rng.next_float())
			* (DishGrid.RADIUS - 10.0)
		)
		var half: Vector2 = Vector2.RIGHT.rotated(_rng.range_float(0.0, PI)) * CUT_LENGTH * 0.5
		sim.prune(middle - half, middle + half)


func _answers() -> bool:
	return _style not in [Style.PASSIVE, Style.NOVICE, Style.CARELESS, Style.HEEDLESS]


func _act_novice(sim: DishSim) -> void:
	if sim.ticks % 60 == 0:
		_resting = _rng.chance(0.5)
	sim.set_steer(steering and not _resting, target.x, target.y)
	# Sees what the dish does, but only half of it and late.
	if sim.stand.is_active() and sim.ticks % NOVICE_ANSWER_TICKS == 0 and _rng.chance(0.6):
		var spot: Vector2 = BotReflexes.stand_burst(sim)
		if spot != Vector2.ZERO:
			sim.burst(spot.x, spot.y)
		BotReflexes.answer_with_cut(sim)
	var pull: Vector2 = sim.stand.assault.pull_spot() if sim.stand.is_active() else Vector2.ZERO
	if pull != Vector2.ZERO and not _resting:
		sim.set_steer(true, pull.x, pull.y)
	if sim.ticks % NOVICE_BURST_TICKS == 0:
		_try_burst(sim)


## The best of a few random strokes across old growth. Empty when none is worth it.
func find_cut(sim: DishSim) -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var best_worth: int = GOOD_CUT - 1
	for attempt: int in 12:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 10.0)
		var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		middle += Vector2.RIGHT.rotated(angle) * distance
		if sim.grid.kind[DishGrid.index_of(middle.x, middle.y)] != DishGrid.MYCELIUM:
			continue
		var half: Vector2 = Vector2.RIGHT.rotated(_rng.range_float(0.0, PI)) * CUT_LENGTH * 0.5
		var worth: int = sim.pruner.worth(middle - half, middle + half, sim.ticks)
		if worth > best_worth:
			best_worth = worth
			best = PackedVector2Array([middle - half, middle + half])
	return best


## Picks what to pull toward: the nearest food or rival core to one of the tips.
func aim(sim: DishSim) -> void:
	steering = false
	if sim.tip_count <= 0:
		return
	var tip: int = _rng.pick_index(sim.tip_count)
	var from: Vector2 = Vector2(sim.tip_x[tip], sim.tip_y[tip])
	var best: float = INF
	var content: DishContent = sim.content
	for node: int in content.node_count():
		if sim.node_alive[node] == 0:
			continue
		var at: Vector2 = Vector2(content.node_x[node], content.node_y[node])
		var distance: float = from.distance_to(at)
		distance *= BotReflexes.cold_detour(sim, at)
		if distance < best:
			best = distance
			target = at
			steering = true
	for line: int in sim.hazards.lines.count():
		var socket: Vector2 = sim.hazards.lines.socket(line)
		var distance: float = from.distance_to(socket)
		if distance < best and not sim.hazards.lines.is_cut(line):
			best = distance
			target = socket
			steering = true
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if not sim.threats.is_colony_alive(colony):
			continue
		if colony == sim.threats.queen and not _answers():
			continue
		var core: Vector2 = sim.threats.core_position(colony)
		var distance: float = from.distance_to(core) * 1.4
		if sim.threats.is_strain(colony):
			# The dish does not fall before the strain does.
			distance *= BotReflexes.STRAIN_FIRST
		if distance < best:
			best = distance
			target = core
			steering = true
	if not steering:
		_aim_at_bare_agar(sim)


## Nothing left to eat: pull the growth over the emptiest part of the dish.
func _aim_at_bare_agar(sim: DishSim) -> void:
	var most: int = 40
	for attempt: int in 6:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 8.0)
		var at: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		at += Vector2.RIGHT.rotated(angle) * distance
		var bare: int = sim.grid.count_kind_in_circle(at.x, at.y, 7.0, DishGrid.EMPTY)
		if bare > most:
			most = bare
			target = at
			steering = true


## A free spot next to the nutrient node that has the most food around it.
func choose_drop(sim: DishSim) -> Vector2:
	var content: DishContent = sim.content
	var best_node: int = -1
	var best_score: float = -1.0
	for node: int in content.node_count():
		var at: Vector2 = Vector2(content.node_x[node], content.node_y[node])
		var score: float = 0.0
		for other: int in content.node_count():
			var distance: float = at.distance_to(
				Vector2(content.node_x[other], content.node_y[other])
			)
			if distance < 36.0:
				score += content.node_value[other] / (8.0 + distance)
		if score > best_score:
			best_score = score
			best_node = node
	if best_node >= 0:
		var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
		var at: Vector2 = Vector2(content.node_x[best_node], content.node_y[best_node])
		var toward: Vector2 = (middle - at).normalized()
		var spot: Vector2 = at + toward * (content.node_radius[best_node] + 4.0)
		if sim.can_drop(spot.x, spot.y):
			return spot
	return _free_spot(sim)


## Bare agar somewhere around the middle of the dish.
func _free_spot(sim: DishSim) -> Vector2:
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	for attempt: int in 30:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = _rng.range_float(0.0, 50.0)
		var spot: Vector2 = middle + Vector2.RIGHT.rotated(angle) * distance
		if sim.can_drop(spot.x, spot.y):
			return spot
	return middle


## A random patch that is dense enough to burst, ZERO when a few tries find none.
func find_burst(sim: DishSim) -> Vector2:
	for attempt: int in 10:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 8.0)
		var x: float = DishGrid.CENTER + cos(angle) * distance
		var y: float = DishGrid.CENTER + sin(angle) * distance
		if sim.can_burst(x, y):
			return Vector2(x, y)
	return Vector2.ZERO


func _try_burst(sim: DishSim) -> void:
	var spot: Vector2 = Vector2.ZERO
	if _answers():
		spot = BotReflexes.stand_burst(sim)
	if _style == Style.AIMER:
		if spot == Vector2.ZERO and sim.ticks - _burst_at >= PATIENT_TICKS:
			spot = BotReflexes.aimed_burst(sim)
			if spot == Vector2.ZERO:
				spot = BotReflexes.full_store(sim)
	elif _style == Style.BURSTER and sim.threats.strains_alive == 0:
		# Taps wherever the growth is thick and looks at nothing.
		pass
	elif spot == Vector2.ZERO and _answers():
		spot = BotReflexes.urgent_burst(sim)
	if spot == Vector2.ZERO and _style in [Style.ACTIVE, Style.BURSTER]:
		spot = BotReflexes.full_store(sim)
	var rare: bool = _style in [Style.PULLER, Style.CUTTER, Style.AIMER]
	var due: bool = _style == Style.PULLER and sim.ticks - _burst_at >= RARE_TICKS
	if spot == Vector2.ZERO and (due or not rare):
		spot = find_burst(sim)
	if spot != Vector2.ZERO and sim.burst(spot.x, spot.y):
		_burst_at = sim.ticks
