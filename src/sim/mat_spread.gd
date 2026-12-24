class_name MatSpread
extends RefCounted
## The mat that thickens behind the tips. A frontier queue spends a budget of new cells per
## tick that grows with the size of the colony, which is what makes a late run fill the dish.

## The mat speeds up this much while a virus runs, with the fever mutation.
const FEVER: float = 1.4
const FURNACE_MELT: float = 0.35

var front: CellQueue = CellQueue.new(DishGrid.CELLS)
## Cells per tick the mat had to spend last.
var last_rate: float = 0.0

var _budget: float = 0.0


func step(sim: DishSim, rng: SimRng) -> void:
	var params: RunParams = sim.params
	var grid: DishGrid = sim.grid
	var surging: bool = sim.pruner.is_surging()
	var rate: float = params.spread_base
	rate += params.spread_per_thousand * float(grid.mycelium_cells) * 0.001
	if surging:
		rate = maxf(rate, 2.0) * Pruner.SPREAD_BOOST
	if sim.is_steering():
		rate *= params.steer_spread
	else:
		rate *= params.hands_off
	if params.rule_fever and sim.hazards.virus.is_running():
		rate *= FEVER
	rate = sim.drive.temper(minf(rate, params.spread_cap) * sim.vitality)
	rate *= sim.tempo.share(sim.ticks, params)
	last_rate = rate
	_budget = minf(_budget + rate, params.spread_cap * 2.0)
	var furnace: bool = params.rule_furnace and surging
	var frost: FrostField = sim.hazards.frost
	var cold: bool = frost.is_cold() and not furnace
	var pops: int = 0
	var max_pops: int = int(_budget) * 3 + 3
	while _budget >= 1.0 and front.count > 0 and pops < max_pops:
		pops += 1
		var cell: int = front.pop()
		if grid.kind[cell] != DishGrid.MYCELIUM:
			continue
		if cold:
			var at: Vector2 = DishGrid.cell_center(cell)
			if not rng.chance(frost.pace(at.x, at.y)):
				# Growth in the cold costs its share of the budget and gives nothing.
				front.push(cell)
				_budget -= 1.0
				continue
		var start: int = rng.range_int(0, 7)
		var hostile: int = -1
		var grown: bool = false
		for step_index: int in 8:
			var neighbor: int = cell + DishGrid.NEIGHBORS[(start + step_index) & 7]
			var neighbor_kind: int = grid.kind[neighbor]
			if neighbor_kind == DishGrid.EMPTY:
				sim.grow(neighbor, cell)
				front.push(cell)
				_budget -= 1.0
				grown = true
				break
			if neighbor_kind == DishGrid.RIVAL and params.rule_toxin:
				if not sim.threats.is_strain(grid.colony[neighbor]):
					hostile = neighbor
			elif neighbor_kind == DishGrid.ANTIBIOTIC and params.rule_resist:
				hostile = neighbor
			elif neighbor_kind == DishGrid.ICE and furnace:
				hostile = neighbor
		if grown or hostile < 0:
			continue
		# Toxin, resistance and the furnace let the mat itself eat into hostile cells, slowly.
		front.push(cell)
		var chance: float = 0.02 if sim.threats.is_core(hostile) else 0.6
		if grid.kind[hostile] == DishGrid.ICE:
			chance = FURNACE_MELT
		if rng.chance(chance):
			sim.take_cell(hostile, cell)
			_budget -= 1.0
