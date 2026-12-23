class_name RunCoach
extends RefCounted
## Teaches by doing: one short hint at a time, with a marker in the dish on the exact spot
## where it works right now. Each hint is gone for good once the player has done the thing.

const STEER_SECONDS: float = 1.2
const LOOK_TICKS: int = 15
const BURST_FROM_TICK: int = 150
const ASLEEP_TICKS: int = 45

var _overlay: DishOverlay
## Looks for good spots with the eyes of the bot; its own randomness never touches the run.
var _scout: BotPlayer = BotPlayer.new(SimRng.new(7))
var _steered: float = 0.0
var _looked_at: int = -LOOK_TICKS
var _asleep_until: int = 0


func _init(overlay: DishOverlay) -> void:
	_overlay = overlay


func start_run() -> void:
	_steered = 0.0
	_asleep_until = 0
	_looked_at = -LOOK_TICKS
	_overlay.clear_marker()


## Key of the hint for this moment, empty when there is nothing to teach.
func update(sim: DishSim, data: Dictionary, delta: float) -> String:
	if sim.is_steering():
		_steered += delta
		if _steered >= STEER_SECONDS:
			SaveProfile.mark_hint(data, "did_steer")
	if sim.pruner.is_surging():
		SaveProfile.mark_hint(data, "did_prune")
	if sim.colonies_killed > 0:
		SaveProfile.mark_hint(data, "did_kill")
	if not SaveProfile.hint_seen(data, "did_steer"):
		return _teach(sim, "HINT_STEER")
	if not SaveProfile.hint_seen(data, "did_burst"):
		return _teach(sim, "HINT_BURST") if sim.ticks > BURST_FROM_TICK else ""
	if not SaveProfile.hint_seen(data, "did_prune"):
		return _teach(sim, "HINT_PRUNE")
	_overlay.clear_marker()
	var urgent: String = _teach_strain(sim, data)
	if not urgent.is_empty():
		return urgent
	if sim.threats.colonies_alive > 0 and not SaveProfile.hint_seen(data, "did_kill"):
		return "HINT_RIVAL"
	return _teach_dish(sim, data)


## A strain comes before everything else, and a mat that fell asleep is told about once a run.
func _teach_strain(sim: DishSim, data: Dictionary) -> String:
	var drops: StrainDrops = sim.hazards.drops
	if drops.caught > 0:
		SaveProfile.mark_hint(data, "did_catch")
	if drops.is_marked() and not SaveProfile.hint_seen(data, "did_catch"):
		_overlay.mark_spot(drops.mark_at, sim.params.burst_radius)
		return "HINT_STRAIN_MARK"
	if sim.threats.strains_alive > 0:
		return "HINT_STRAIN"
	if sim.stand.is_active():
		# Which verb answers this dish. Whether the ring closes says the plate beside it.
		return "HINT_STAND_%d" % sim.spec.dish
	if sim.drive.is_held_back:
		_asleep_until = sim.ticks + ASLEEP_TICKS
	return "HINT_ASLEEP" if sim.ticks < _asleep_until else ""


## The later dishes bring one new thing to do each. The word comes when it is needed.
func _teach_dish(sim: DishSim, data: Dictionary) -> String:
	var hazards: DishHazards = sim.hazards
	if hazards.stream.kills > 0:
		SaveProfile.mark_hint(data, "did_swat")
	if hazards.virus.cures > 0:
		SaveProfile.mark_hint(data, "did_cure")
	if hazards.frost.shattered > 0:
		SaveProfile.mark_hint(data, "did_shatter")
	if hazards.lines.lines_left < hazards.lines.count():
		SaveProfile.mark_hint(data, "did_unplug")
	if hazards.shifts.is_active() and hazards.shifts.current < 0 and hazards.shifts.coming >= 0:
		return "HINT_SHIFT_%d" % hazards.shifts.coming
	if hazards.stream.swimmers_alive() > 0 and not SaveProfile.hint_seen(data, "did_swat"):
		return "HINT_SWIMMER"
	if hazards.virus.mark_tick >= 0 and not SaveProfile.hint_seen(data, "did_cure"):
		_overlay.mark_spot(hazards.virus.mark_at, sim.params.burst_radius)
		return "HINT_NEEDLE"
	if hazards.frost.ice_cells > 40 and not SaveProfile.hint_seen(data, "did_shatter"):
		return "HINT_ICE"
	if hazards.lines.count() > 0 and not SaveProfile.hint_seen(data, "did_unplug"):
		return "HINT_SOCKET"
	return ""


## Shows the hint only while there is a place to do it.
func _teach(sim: DishSim, key: String) -> String:
	if sim.ticks - _looked_at >= LOOK_TICKS:
		_looked_at = sim.ticks
		_look(sim, key)
	return key if _overlay.has_marker() else ""


func _look(sim: DishSim, key: String) -> void:
	match key:
		"HINT_STEER":
			_scout.aim(sim)
			if _scout.steering:
				_overlay.mark_spot(_scout.target, 5.0)
		"HINT_BURST":
			if _overlay.has_spot() and sim.can_burst(_overlay.marker.x, _overlay.marker.y):
				return
			var spot: Vector2 = _scout.find_burst(sim)
			_overlay.clear_marker()
			if spot != Vector2.ZERO:
				_overlay.mark_spot(spot, sim.params.burst_radius)
		"HINT_PRUNE":
			var cut: PackedVector2Array = _overlay.marker_cut
			if (
				cut.size() == 2
				and sim.pruner.worth(cut[0], cut[1], sim.ticks) >= BotPlayer.GOOD_CUT
			):
				return
			_overlay.clear_marker()
			cut = _scout.find_cut(sim)
			if cut.size() == 2:
				_overlay.mark_cut(cut)
