class_name ChainReaction
extends RefCounted
## Finds food. Holds the pending shots of the chain reaction mutation: an eaten nutrient
## shoots a hypha at the nearest node that is left, a few ticks later.

const RANGE: float = 42.0
const DELAY: int = 5
const SMELL_RANGE: float = 16.0
## A bite sets off this many shots in a row, then somebody has to lead the colony on.
const LINKS: int = 3

var _content: DishContent
var _from: PackedInt32Array = PackedInt32Array()
var _to: PackedInt32Array = PackedInt32Array()
var _due: PackedInt32Array = PackedInt32Array()
## How deep in a chain each node was hit.
var _link: Dictionary[int, int] = {}


func _init(content: DishContent) -> void:
	_content = content


func pending() -> int:
	return _due.size()


## Turns a tip a little toward food it can smell.
func bend(alive: PackedByteArray, x: float, y: float, dir: float) -> float:
	var target: int = nearest_food(alive, x, y, SMELL_RANGE)
	if target < 0:
		return dir
	var want: float = atan2(_content.node_y[target] - y, _content.node_x[target] - x)
	return dir + clampf(angle_difference(dir, want), -0.3, 0.3)


## The nearest living node within limit of a point, -1 when there is none. Sun blooms have
## no smell: the player has to bring the colony to them.
func nearest_food(alive: PackedByteArray, x: float, y: float, limit: float) -> int:
	var best: float = limit * limit
	var target: int = -1
	for node: int in alive.size():
		if alive[node] == 0 or _content.node_bloom[node] != 0:
			continue
		var dx: float = _content.node_x[node] - x
		var dy: float = _content.node_y[node] - y
		var distance: float = dx * dx + dy * dy
		if distance < best and not _to.has(node):
			best = distance
			target = node
	return target


## Aims a shot from an eaten node at the nearest one that is not already a target.
func queue_from(node: int, alive: PackedByteArray, tick: int) -> void:
	var link: int = _link.get(node, 0)
	if link >= LINKS:
		return
	var target: int = nearest_food(alive, _content.node_x[node], _content.node_y[node], RANGE)
	if target < 0:
		return
	_link[target] = link + 1
	_from.append(node)
	_to.append(target)
	_due.append(tick + DELAY)


## Shots that fire now, as pairs of node indexes (from, to).
func take_due(tick: int) -> PackedInt32Array:
	var due: PackedInt32Array = PackedInt32Array()
	var index: int = 0
	while index < _due.size():
		if _due[index] > tick:
			index += 1
			continue
		due.append(_from[index])
		due.append(_to[index])
		_from.remove_at(index)
		_to.remove_at(index)
		_due.remove_at(index)
	return due


## Fires what is due: a hypha shoots straight from an eaten node to the next one.
func fire(sim: DishSim) -> void:
	var due: PackedInt32Array = take_due(sim.ticks)
	for pair: int in range(0, due.size(), 2):
		var target: int = due[pair + 1]
		if sim.node_alive[target] == 0:
			continue
		var from: Vector2 = _content.node_position(due[pair])
		var to: Vector2 = _content.node_position(target)
		sim.events.add(SimEvents.Kind.ZAP, from.x, from.y, 0.0, to.x, to.y)
		var last: int = DishGrid.index_of(from.x, from.y)
		for cell: int in DishGrid.cells_on_line(from, to):
			if sim.grid.kind[cell] == DishGrid.EMPTY:
				sim.grow(cell, last)
			if sim.grid.kind[cell] == DishGrid.MYCELIUM:
				last = cell
