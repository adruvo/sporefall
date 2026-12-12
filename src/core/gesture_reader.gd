class_name GestureReader
extends RefCounted
## Turns one pointer (finger, mouse or the gamepad cursor) into the three actions of the
## game, so everything works with one finger:
##   hold or slow drag = steer, fast swipe = cut, short tap = tap.
## Positions are in dish grid cells, times in seconds.

const TAP_SECONDS: float = 0.25
const TAP_DISTANCE: float = 4.0
## Pointer speed in cells per second above which a move is a cut.
const CUT_SPEED: float = 170.0
## Once cutting, it continues down to this speed so one swipe is one cut.
const CUT_KEEP_SPEED: float = 80.0
const IDLE_SECONDS: float = 0.09

var pressed: bool = false
var cutting: bool = false
var position: Vector2 = Vector2.ZERO
var tap_position: Vector2 = Vector2.ZERO

var _press_time: float = 0.0
var _press_position: Vector2 = Vector2.ZERO
var _last_time: float = 0.0
var _speed: float = 0.0
var _travel: float = 0.0
var _has_cut: bool = false
var _force_cut: bool = false
var _cuts: PackedVector2Array = PackedVector2Array()
var _tap: bool = false


## True while the pointer is down and not slicing: the colony is pulled toward it.
func is_steering() -> bool:
	return pressed and not cutting


## force_cut makes every move of this press a cut (right mouse button, prune key).
func press(at: Vector2, time: float, force_cut: bool = false) -> void:
	pressed = true
	cutting = false
	position = at
	_press_time = time
	_press_position = at
	_last_time = time
	_speed = 0.0
	_travel = 0.0
	_has_cut = false
	_force_cut = force_cut


func move(at: Vector2, time: float) -> void:
	if not pressed:
		position = at
		_last_time = time
		return
	var distance: float = position.distance_to(at)
	var elapsed: float = maxf(time - _last_time, 0.004)
	_speed = lerpf(_speed, distance / elapsed, 0.6)
	_travel = maxf(_travel, _press_position.distance_to(at))
	var limit: float = CUT_KEEP_SPEED if cutting else CUT_SPEED
	cutting = _force_cut or _speed >= limit
	if cutting and distance > 0.05:
		_cuts.append(position)
		_cuts.append(at)
		_has_cut = true
	position = at
	_last_time = time


## Call every frame: a pointer that stopped moving stops cutting.
func idle(time: float) -> void:
	if pressed and not _force_cut and time - _last_time > IDLE_SECONDS:
		_speed = 0.0
		cutting = false


func release(at: Vector2, time: float) -> void:
	if not pressed:
		return
	move(at, time)
	pressed = false
	cutting = false
	var quick: bool = time - _press_time <= TAP_SECONDS
	if quick and _travel <= TAP_DISTANCE and not _has_cut:
		_tap = true
		tap_position = _press_position


## Forgets the current press without a tap (pause, focus loss).
func cancel() -> void:
	pressed = false
	cutting = false
	_tap = false
	_cuts.clear()


## Cut segments since the last call as pairs of points (from, to, from, to, ...).
func take_cuts() -> PackedVector2Array:
	var result: PackedVector2Array = _cuts.duplicate()
	_cuts.clear()
	return result


## True once after a tap; the spot is in tap_position.
func take_tap() -> bool:
	var result: bool = _tap
	_tap = false
	return result
