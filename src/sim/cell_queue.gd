class_name CellQueue
extends RefCounted
## Ring queue of cell indexes without duplicates. Used as the growth front of a colony:
## bounded work per tick instead of scanning the whole grid.

var count: int = 0

var _items: PackedInt32Array = PackedInt32Array()
var _queued: PackedByteArray = PackedByteArray()
var _head: int = 0
var _tail: int = 0
var _capacity: int = 0


func _init(capacity: int) -> void:
	_capacity = maxi(capacity, 1)
	_items.resize(_capacity)
	_queued.resize(_capacity)


## Adds a cell. Returns false when it is already waiting in the queue.
func push(index: int) -> bool:
	if _queued[index] != 0:
		return false
	_queued[index] = 1
	_items[_tail] = index
	_tail = (_tail + 1) % _capacity
	count += 1
	return true


## Oldest cell, -1 when the queue is empty.
func pop() -> int:
	if count <= 0:
		return -1
	var index: int = _items[_head]
	_head = (_head + 1) % _capacity
	count -= 1
	_queued[index] = 0
	return index


func has(index: int) -> bool:
	return _queued[index] != 0
