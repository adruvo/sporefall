class_name FoodStores
extends RefCounted
## What a hoarder keeps: every bite of food stays in the mat as a store. A burst on top of it
## breaks it open, which pays once more and throws extra spores.

const SPORES: int = 2
const MOST_SPORES: int = 8
## Share of the first price that an opened store pays.
const SECOND_PRICE: float = 0.2
const REACH: float = 4.0

var spots: PackedVector2Array = PackedVector2Array()
var worth: PackedFloat32Array = PackedFloat32Array()
## Stores that were opened in this run.
var opened: int = 0


func keep(at: Vector2, value: float) -> void:
	spots.append(at)
	worth.append(value)


## Opens every store near a burst. Returns how many (x) and what they pay (y).
func open_near(at: Vector2, radius: float) -> Vector2:
	var found: Vector2 = Vector2.ZERO
	for index: int in range(spots.size() - 1, -1, -1):
		if spots[index].distance_to(at) > radius + REACH:
			continue
		found += Vector2(1.0, worth[index] * SECOND_PRICE)
		spots.remove_at(index)
		worth.remove_at(index)
	opened += int(found.x)
	return found
