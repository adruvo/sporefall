class_name LabShifts
extends RefCounted
## The beat of the last dish. Its machines never work together: one has the shift, then the
## dish breathes while the next one announces itself. What the lab drops comes only in these
## pauses, so there is one thing to answer at a time. A machine without power is skipped.

enum Change { NONE, ANNOUNCED, STARTED, ENDED }

const SHIFT_TICKS: int = 240
const PAUSE_TICKS: int = 100
## The pause when one machine is left.
const LONE_PAUSE_TICKS: int = 190
## Both while the dish makes its last stand.
const FAST_SHIFT: int = 120
const FAST_PAUSE: int = 45

## The machine that works right now, -1 in a pause.
var current: int = -1
## The one whose turn comes next, -1 once all are dead.
var coming: int = -1
var hurry: bool = false

var _alive: PackedByteArray = PackedByteArray()
var _gone: int = 0
var _length: int = PAUSE_TICKS


func _init(machines: int, rng: SimRng) -> void:
	if machines <= 0:
		return
	_alive.resize(machines)
	_alive.fill(1)
	coming = rng.range_int(0, machines - 1)


func is_active() -> bool:
	return not _alive.is_empty()


func alive() -> int:
	return _alive.count(1)


## Share of the shift or of the pause that is over, 0 to 1.
func progress() -> float:
	return clampf(float(_gone) / float(maxi(_length, 1)), 0.0, 1.0)


## The power line of a machine is cut. Its shift ends with it.
func lose(machine: int) -> void:
	_alive[machine] = 0
	if machine == current:
		current = -1
		_rest()
	if machine == coming or (coming < 0 and current < 0):
		coming = _after(machine)


## One tick. held keeps a pause open while something else has the attention.
func step(held: bool) -> Change:
	if coming < 0 and current < 0:
		return Change.NONE
	_gone += 1
	if current >= 0:
		if _gone < _length:
			return Change.NONE
		coming = _after(current)
		current = -1
		_rest()
		return Change.ENDED
	if held:
		_gone = mini(_gone, 1)
		return Change.NONE
	if _gone == 2:
		return Change.ANNOUNCED
	if _gone < _length:
		return Change.NONE
	current = coming
	coming = -1
	_gone = 0
	_length = FAST_SHIFT if hurry else SHIFT_TICKS
	return Change.STARTED


func _rest() -> void:
	_gone = 0
	_length = LONE_PAUSE_TICKS if alive() == 1 else PAUSE_TICKS
	if hurry:
		_length = FAST_PAUSE


func _after(machine: int) -> int:
	for further: int in range(1, _alive.size() + 1):
		var next: int = (machine + further) % _alive.size()
		if _alive[next] != 0:
			return next
	return -1
