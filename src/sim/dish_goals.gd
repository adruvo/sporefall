class_name DishGoals
extends RefCounted
## The marks on the rim of a dish. The last one consumes it; the ones before it are small
## victories on the way, so every run has a goal that is within reach. A mark counts once
## per dish and pays biomass.

## Share of the dish that has to be covered, from the first mark to the last.
const STEPS: PackedFloat32Array = [0.2, 0.4, 0.6, 0.9]
## Biomass paid for each mark. The last one is paid by the sim as the consume bonus.
const REWARDS: PackedInt32Array = [40, 90, 180, 0]


## The next mark for somebody who has already covered this much.
static func next_after(best: float) -> float:
	for step: float in STEPS:
		if best < step:
			return step
	return STEPS[STEPS.size() - 1]


## The highest mark that lies between the old best and the new coverage, 0 without one.
static func passed(before: float, now: float) -> float:
	var found: float = 0.0
	for step: float in STEPS:
		if before < step and now >= step:
			found = step
	return found


## Biomass for all marks between the old best and the new coverage.
static func reward(before: float, now: float) -> int:
	var total: int = 0
	for index: int in STEPS.size():
		if before < STEPS[index] and now >= STEPS[index]:
			total += REWARDS[index]
	return total
