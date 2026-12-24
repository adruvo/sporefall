class_name BurstTempo
extends RefCounted
## The rhythm of the bursts, for the two sides of the spore fork. A cloud keeps the mat growing
## fast as long as one burst follows the other. A mortar that hits something sets it going for a
## while, and one that misses tires it for a moment. An ordinary colony has no rhythm.

## Growth of the mat while the rhythm holds, and that of a cloud while it is broken.
const BREATH: float = 2.3
const FLAT: float = 0.65
## Growth after a hit of the mortar, and for how many ticks.
const STRUCK: float = 1.6
const HIT_TICKS: int = 90
## Growth after a shot that hit nothing, and ticks until the mat has got over it.
const TIRED: float = 0.4
const TIRED_TICKS: int = 75

var _burst_at: int = -1000
var _breath_until: int = -1
var _struck_until: int = -1
var _tired_until: int = -1
var _paid: bool = false


## A burst of any kind. One that hit something itself, a mark or a store of food, cannot tire the
## mat, wherever its heavy spore comes down.
func burst(tick: int, params: RunParams, hit: bool) -> void:
	# One burst alone is no rhythm yet.
	if tick - _burst_at <= params.breath_ticks:
		_breath_until = tick + params.breath_ticks
	_burst_at = tick
	_paid = hit


## A heavy spore came down.
func landed(tick: int, hit: bool) -> void:
	if hit:
		_struck_until = tick + HIT_TICKS
		_tired_until = tick
	elif not _paid:
		_tired_until = tick + TIRED_TICKS


func is_tired(tick: int) -> bool:
	return tick < _tired_until


## Whether a rhythm that holds or a hit makes the mat grow faster now.
func is_quick(tick: int) -> bool:
	return not is_tired(tick) and tick < maxi(_struck_until, _breath_until)


## Share of its usual pace at which the mat grows now.
func share(tick: int, params: RunParams) -> float:
	if tick < _tired_until:
		return TIRED
	if tick < _struck_until:
		return STRUCK
	if tick < _breath_until:
		return BREATH
	return FLAT if params.breath_ticks > 0 else 1.0
