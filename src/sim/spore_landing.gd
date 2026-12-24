class_name SporeLanding
extends RefCounted
## What happens where a spore comes down: it roots as a small patch and burns the same hole
## into hostile ground. The heavy one of the mortar breaks everything, a rival core too.


## Everything was lost to the enemy of the dish: one spore survived somewhere.
static func start_over(sim: DishSim) -> void:
	for attempt: int in 30:
		var spot: Vector2 = Vector2.RIGHT.rotated(sim.random_turn()) * float(attempt) * 2.0
		spot += sim.origin
		if sim.can_drop(spot.x, spot.y):
			sim.seed_colony(spot.x, spot.y, DishSim.START_TIPS, sim.params.tip_life)
			sim.events.add(SimEvents.Kind.DROP, spot.x, spot.y)
			return


static func land(sim: DishSim, target: Vector2, heavy: bool) -> void:
	var grid: DishGrid = sim.grid
	var params: RunParams = sim.params
	var cell: int = DishGrid.index_of(target.x, target.y)
	if grid.kind[cell] == DishGrid.WALL:
		return
	if grid.kind[cell] == DishGrid.ANTIBIOTIC and not params.rule_resist and not heavy:
		sim.events.add(SimEvents.Kind.FIZZ, target.x, target.y)
		return
	var patch: float = DishHazards.MORTAR_PATCH if heavy else params.spore_patch
	var broken: int = 0
	for spot: int in grid.cells_in_circle(target.x, target.y, patch):
		match grid.kind[spot]:
			DishGrid.EMPTY:
				sim.grow(spot)
			DishGrid.RIVAL:
				if heavy or not sim.threats.is_core(spot):
					sim.take_cell(spot)
					broken += 1
			DishGrid.ANTIBIOTIC:
				if params.rule_resist or heavy:
					sim.take_cell(spot)
					broken += 1
			DishGrid.ICE:
				sim.take_cell(spot)
				broken += 1
	sim.hazards.slash(sim, target, target)
	var hit: bool = heavy and sim.hazards.crash(sim, target, broken)
	# In the last stand everybody shoots in a hurry: a miss there costs only the shot.
	if hit or (heavy and not sim.stand.is_active()):
		sim.tempo.landed(sim.ticks, hit)
	var base_angle: float = sim.random_turn()
	var life: float = params.tip_life * params.spore_tip_life
	var tips: int = (14 if hit else 5) if heavy else 3
	for tip: int in tips:
		var angle: float = base_angle + TAU * float(tip) / float(tips)
		sim.spawn_tip(target.x, target.y, angle, life, params.max_tips * 2)
	var kind: SimEvents.Kind = SimEvents.Kind.MORTAR if heavy else SimEvents.Kind.SPORE_LAND
	sim.events.add(kind, target.x, target.y, 0.0, patch)
