class_name SporeCloud
extends RefCounted
## Spores in flight between a burst (or a jumping tip) and the spot where they land.

var count: int = 0
var from: PackedVector2Array = PackedVector2Array()
var to: PackedVector2Array = PackedVector2Array()
var eta: PackedInt32Array = PackedInt32Array()
var total: PackedInt32Array = PackedInt32Array()


## Launches a spore. The flight is shortened until the target is inside the dish.
func launch(x: float, y: float, angle: float, distance: float) -> void:
	var reach: float = distance
	var target: Vector2 = Vector2(x + cos(angle) * reach, y + sin(angle) * reach)
	while not DishGrid.inside_dish(target.x, target.y) and reach > 1.0:
		reach *= 0.8
		target = Vector2(x + cos(angle) * reach, y + sin(angle) * reach)
	var flight: int = 10 + int(reach * 0.35)
	from.append(Vector2(x, y))
	to.append(target)
	eta.append(flight)
	total.append(flight)
	count += 1


## Advances one tick and returns the targets of the spores that landed now.
func step() -> PackedVector2Array:
	var landed: PackedVector2Array = PackedVector2Array()
	var index: int = 0
	while index < count:
		eta[index] -= 1
		if eta[index] > 0:
			index += 1
			continue
		landed.append(to[index])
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
