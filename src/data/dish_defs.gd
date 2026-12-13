class_name DishDefs
extends RefCounted
## The dishes (biomes) and how each one escalates. The lab reacts to the colony: every few
## runs on a dish it adds something new, which is the tier.

const DISH_AGAR: int = 0
const DISH_UV: int = 1
## Dishes that exist in this build. 1.0 has five.
const DISH_COUNT: int = 2
const MAX_TIER: int = 4
## Runs on a dish after which each tier starts.
const TIER_RUNS: PackedInt32Array = [0, 2, 4, 7, 10]
## The colony is strong by then, so the second dish shows its hazards faster.
const TIER_RUNS_UV: PackedInt32Array = [0, 1, 2, 3, 5]


static func name_key(dish: int) -> String:
	return "DISH_NAME_%d" % clampi(dish, 0, DISH_COUNT - 1)


static func tier_for_runs(runs: int, dish: int = DISH_AGAR) -> int:
	var tier: int = 0
	var steps: PackedInt32Array = TIER_RUNS_UV if dish == DISH_UV else TIER_RUNS
	for index: int in steps.size():
		if runs >= steps[index]:
			tier = index
	return tier


## Translation key of the news line shown when a tier is seen for the first time.
static func tier_news_key(dish: int, tier: int) -> String:
	return "NEWS_%d_%d" % [clampi(dish, 0, DISH_COUNT - 1), clampi(tier, 0, MAX_TIER)]


static func spec(dish: int, tier: int) -> DishSpec:
	var result: DishSpec = DishSpec.new()
	result.dish = clampi(dish, 0, DISH_COUNT - 1)
	result.tier = clampi(tier, 0, MAX_TIER)
	if result.dish == DISH_UV:
		_fill_uv(result)
	else:
		_fill_agar(result)
	return result


static func _fill_agar(result: DishSpec) -> void:
	var tier: int = result.tier
	result.nutrients_small = 8 + tier
	result.nutrients_medium = 3 + mini(tier, 3)
	result.nutrients_large = [0, 1, 1, 2, 2][tier]
	result.crystals = [0, 0, 1, 1, 2][tier]
	result.rivals = [0, 1, 1, 2, 3][tier]
	result.rival_radius = [5.0, 5.0, 5.5, 6.0, 6.5][tier]
	result.rival_growth = [0.0, 0.25, 0.35, 0.6, 0.9][tier]
	result.rival_bite = [0.0, 0.04, 0.06, 0.1, 0.14][tier]
	result.antibiotics = [0, 0, 1, 2, 2][tier]
	result.antibiotic_radius = 8.0 if tier < 4 else 9.0
	result.goal = 0.9


static func _fill_uv(result: DishSpec) -> void:
	var tier: int = result.tier
	result.nutrients_small = 9 + tier
	result.nutrients_medium = 5
	result.nutrients_large = 3
	result.crystals = [1, 1, 2, 2, 3][tier]
	result.rivals = [1, 1, 2, 3, 3][tier]
	result.rival_radius = 6.5
	result.rival_growth = [0.8, 0.8, 1.0, 2.2, 2.6][tier]
	result.rival_bite = 0.14
	result.light_rivals = tier >= 3
	result.antibiotics = 1
	result.antibiotic_radius = 8.0
	result.shades = 3
	result.blooms = [0, 3, 3, 4, 5][tier]
	result.flash_period = [0, 0, 210, 190, 170][tier]
	result.uv_lamps = 1 if tier < 4 else 2
	result.uv_width = 0.85 if tier < 4 else 0.5
	result.uv_speed = 0.011
	result.uv_burn = 330.0 + 30.0 * float(tier)
	result.goal = 0.9
