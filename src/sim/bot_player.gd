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
}

## Old growth a cut has to free before the bot bothers.
const GOOD_CUT: int = 18
const PRUNE_TICKS: int = 45
const CUT_LENGTH: float = 14.0
const RETARGET_TICKS: int = 12
const BURST_TICKS: int = 20

## Where the bot is pulling right now, in grid cells. Valid while steering is true.
var target: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
var steering: bool = false

var _rng: SimRng
var _resting: bool = false
var _style: Style = Style.ACTIVE


func _init(rng: SimRng, style: Style = Style.ACTIVE) -> void:
	_rng = rng
	_style = style


## Call once before every sim step.
func act(sim: DishSim) -> void:
	if sim.phase == DishSim.Phase.READY:
		var spot: Vector2 = choose_drop(sim)
		sim.drop_spore(spot.x, spot.y)
		return
	if sim.phase != DishSim.Phase.RUNNING or _style == Style.PASSIVE:
		return
	if sim.ticks % RETARGET_TICKS == 0:
		aim(sim)
	# Rest when the energy is gone and come back once it has built up again.
	if sim.energy < 4.0:
		_resting = true
	elif sim.energy > sim.params.energy_max * 0.4:
		_resting = false
	sim.set_steer(steering and not _resting, target.x, target.y)
	if sim.ticks % BURST_TICKS == 0 and sim.ticks >= sim.burst_ready_tick:
		_try_burst(sim)
	if _style == Style.ACTIVE and sim.ticks % PRUNE_TICKS == 0 and not sim.pruner.is_surging():
		var cut: PackedVector2Array = find_cut(sim)
		if cut.size() == 2:
			sim.prune(cut[0], cut[1])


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
		if distance < best:
			best = distance
			target = at
			steering = true
	for colony: int in range(1, sim.threats.colony_count() + 1):
		if not sim.threats.is_colony_alive(colony):
			continue
		var core: Vector2 = sim.threats.core_position(colony)
		var distance: float = from.distance_to(core) * 1.4
		if distance < best:
			best = distance
			target = core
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
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	if best_node >= 0:
		var at: Vector2 = Vector2(content.node_x[best_node], content.node_y[best_node])
		var toward: Vector2 = (middle - at).normalized()
		var spot: Vector2 = at + toward * (content.node_radius[best_node] + 4.0)
		if sim.can_drop(spot.x, spot.y):
			return spot
	for attempt: int in 30:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = _rng.range_float(0.0, 50.0)
		var spot: Vector2 = middle + Vector2.RIGHT.rotated(angle) * distance
		if sim.can_drop(spot.x, spot.y):
			return spot
	return middle


func _try_burst(sim: DishSim) -> void:
	for attempt: int in 10:
		var angle: float = _rng.range_float(0.0, TAU)
		var distance: float = sqrt(_rng.next_float()) * (DishGrid.RADIUS - 8.0)
		var x: float = DishGrid.CENTER + cos(angle) * distance
		var y: float = DishGrid.CENTER + sin(angle) * distance
		if sim.burst(x, y):
			return
