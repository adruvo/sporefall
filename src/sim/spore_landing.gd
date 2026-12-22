class_name SporeLanding
extends RefCounted
## What happens where a spore comes down: it roots as a small patch and burns the same hole
## into hostile ground. The heavy one of the mortar breaks everything, a rival core too.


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
	for hit: int in grid.cells_in_circle(target.x, target.y, patch):
		match grid.kind[hit]:
			DishGrid.EMPTY:
				sim.grow(hit)
			DishGrid.RIVAL:
				if heavy or not sim.threats.is_core(hit):
					sim.take_cell(hit)
			DishGrid.ANTIBIOTIC:
				if params.rule_resist or heavy:
					sim.take_cell(hit)
			DishGrid.ICE:
				sim.take_cell(hit)
	sim.hazards.slash(sim, target, target)
	var base_angle: float = sim.random_turn()
	var life: float = params.tip_life * params.spore_tip_life
	var tips: int = 6 if heavy else 3
	for tip: int in tips:
		var angle: float = base_angle + TAU * float(tip) / float(tips)
		sim.spawn_tip(target.x, target.y, angle, life, params.max_tips * 2)
	var kind: SimEvents.Kind = SimEvents.Kind.MORTAR if heavy else SimEvents.Kind.SPORE_LAND
	sim.events.add(kind, target.x, target.y, 0.0, patch)
