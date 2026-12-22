class_name SporeCloud
extends RefCounted
## Spores in flight between a burst (or a jumping tip) and the spot where they land.

var count: int = 0
var from: PackedVector2Array = PackedVector2Array()
var to: PackedVector2Array = PackedVector2Array()
var eta: PackedInt32Array = PackedInt32Array()
var total: PackedInt32Array = PackedInt32Array()
## 1 for the one big spore of the mortar.
var heavy: PackedByteArray = PackedByteArray()
## Parallel to the last answer of step(): which of the landed spores were heavy.
var landed_heavy: PackedByteArray = PackedByteArray()


## Launches a spore. The flight is shortened until the target is inside the dish.
func launch(x: float, y: float, angle: float, distance: float) -> void:
	var reach: float = distance
	var target: Vector2 = Vector2(x + cos(angle) * reach, y + sin(angle) * reach)
	while not DishGrid.inside_dish(target.x, target.y) and reach > 1.0:
		reach *= 0.8
		target = Vector2(x + cos(angle) * reach, y + sin(angle) * reach)
	launch_at(Vector2(x, y), target, false)


## Launches a spore at a spot. Outside the dish it comes down at the rim.
func launch_at(start: Vector2, target: Vector2, is_heavy: bool) -> void:
	var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	var spot: Vector2 = middle + (target - middle).limit_length(DishGrid.RADIUS - 1.0)
	var flight: int = 10 + int(start.distance_to(spot) * 0.35)
	from.append(start)
	to.append(spot)
	eta.append(flight)
	total.append(flight)
	heavy.append(1 if is_heavy else 0)
	count += 1


## Advances one tick and returns the targets of the spores that landed now.
func step() -> PackedVector2Array:
	var landed: PackedVector2Array = PackedVector2Array()
	landed_heavy.clear()
	var index: int = 0
	while index < count:
		eta[index] -= 1
		if eta[index] > 0:
			index += 1
			continue
		landed.append(to[index])
		landed_heavy.append(heavy[index])
		heavy.remove_at(index)
		from.remove_at(index)
		to.remove_at(index)
		eta.remove_at(index)
		total.remove_at(index)
		count -= 1
	return landed


## Where spore index is right now, between start and target.
func position_of(index: int, alpha: float = 0.0) -> Vector2:
	var flown: float = float(total[index] - eta[index]) + alpha
	return from[index].lerp(to[index], clampf(flown / float(maxi(total[index], 1)), 0.0, 1.0))


## 0 at launch, 1 at landing.
func progress_of(index: int, alpha: float = 0.0) -> float:
	var flown: float = float(total[index] - eta[index]) + alpha
	return clampf(flown / float(maxi(total[index], 1)), 0.0, 1.0)
