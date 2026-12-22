class_name ScreenShake
extends RefCounted
## The rare push a very big moment gives to the picture: one soft swing down, up and to rest.
## It never adds up and is never random, and after it the picture stands still for a while,
## whatever happens. Everything that happens more often than about once in 20 seconds shows
## its weight in the colony instead (DishView.ripple). strength comes from the screen shake
## setting; 0 and reduced motion mean no movement at all.

## The most the picture moves, in pixels at 1080p.
const MOST: float = 5.0
const SECONDS: float = 0.36
const REST_SECONDS: float = 6.0
## sin(TAU * u) * (1 - u)^2 never gets higher than this.
const CREST: float = 0.62

var strength: float = 1.0

var _age: float = SECONDS + REST_SECONDS


## Starts a swing. False when the picture has to stand still.
func swing() -> bool:
	if strength <= 0.0 or Juice.reduced_motion or _age < SECONDS + REST_SECONDS:
		return false
	_age = 0.0
	return true


func is_active() -> bool:
	return _age < SECONDS


## Moves on by a frame and returns the offset for it.
func update(delta: float) -> Vector2:
	_age += delta
	if not is_active() or Juice.reduced_motion:
		return Vector2.ZERO
	var share: float = _age / SECONDS
	var wave: float = sin(TAU * share) * (1.0 - share) * (1.0 - share) / CREST
	return Vector2(0.0, wave * MOST * clampf(strength, 0.0, 1.0))
