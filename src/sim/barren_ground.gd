class_name BarrenGround
extends RefCounted
## Gel that was scorched so badly that nothing grows on it for a while. It looks and works like
## the scab of a cut and opens by itself, cell by cell.

## Ticks between the first and the last cell of one wound that opens again.
const SPREAD: int = 20

var _cells: PackedInt32Array = PackedInt32Array()
var _due: PackedInt32Array = PackedInt32Array()
var _from: int = 0


## Burns the cells of a wound. keep is the chance that growth withstands. Returns how many
## cells the colony lost. Every wound of one owner has to rest equally long.
func scorch(sim: DishSim, cells: PackedInt32Array, ticks: int, keep: float, rng: SimRng) -> int:
	var gone: int = 0
	var stays: float = maxf(keep, sim.params.scorch_keep)
	var burnt: PackedInt32Array = PackedInt32Array()
	for cell: int in cells:
		var kind: int = sim.grid.kind[cell]
		if kind == DishGrid.MYCELIUM:
			if rng.chance(stays):
				continue
			sim.hazards.virus.forget(cell)
			gone += 1
		elif kind != DishGrid.EMPTY:
			continue
		sim.grid.set_scab(cell)
		burnt.append(cell)
	for index: int in burnt.size():
		var other: int = rng.range_int(0, burnt.size() - 1)
		var cell: int = burnt[index]
		burnt[index] = burnt[other]
		burnt[other] = cell
	var rest: int = int(float(ticks) * sim.params.heal_time)
	for index: int in burnt.size():
		_cells.append(burnt[index])
		@warning_ignore("integer_division")
		_due.append(sim.ticks + rest + index * SPREAD / burnt.size())
	return gone


func step(sim: DishSim) -> void:
	while _from < _cells.size() and _due[_from] <= sim.ticks:
		if sim.grid.kind[_cells[_from]] == DishGrid.SCAB:
			sim.lose_cell(_cells[_from])
		_from += 1


## Cells that are still barren.
func count() -> int:
	return _cells.size() - _from
