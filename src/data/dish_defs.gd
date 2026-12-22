class_name DishDefs
extends RefCounted
## The dishes (biomes) and how each one escalates. The lab reacts to the colony: every few
## runs on a dish it adds something new, which is the tier.

const DISH_AGAR: int = 0
const DISH_UV: int = 1
const DISH_COLD: int = 2
const DISH_REACTOR: int = 3
const DISH_BLOOD: int = 4
const DISH_LAB: int = 5
const DISH_COUNT: int = 6
const MAX_TIER: int = 4
## Runs on a dish after which each tier starts.
const TIER_RUNS: PackedInt32Array = [0, 2, 3, 5, 8]
## The colony is strong by then, so the later dishes show their hazards faster.
const TIER_RUNS_UV: PackedInt32Array = [0, 1, 2, 3, 5]
const TIER_RUNS_LATE: PackedInt32Array = [0, 1, 2, 4, 6]
## Share of its ground a colony gets used to by playing on it, by dish, and in how many runs.
const PRACTICE: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.5]
const PRACTICE_RUNS: int = 11
## Cells per tick that the poison of the longest last stand kills. The lamps burn for
## themselves and need little of it.
const POISON: PackedFloat32Array = [34.0, 7.0, 30.0, 21.0, 22.0, 24.0]


static func name_key(dish: int) -> String:
	return "DISH_NAME_%d" % clampi(dish, 0, DISH_COUNT - 1)


static func tier_for_runs(runs: int, dish: int = DISH_AGAR) -> int:
	var tier: int = 0
	var steps: PackedInt32Array = TIER_RUNS_LATE
	if dish <= DISH_AGAR:
		steps = TIER_RUNS
	elif dish == DISH_UV:
		steps = TIER_RUNS_UV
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
	result.poison = POISON[result.dish]
	match result.dish:
		DISH_UV:
			_fill_uv(result)
		DISH_COLD:
			_fill_cold(result)
		DISH_REACTOR:
			_fill_reactor(result)
		DISH_BLOOD:
			_fill_blood(result)
		DISH_LAB:
			_fill_lab(result)
		_:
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
	result.strain_drops = [0, 0, 0, 1, 2][tier]
	result.gel = [1.0, 1.0, 0.9, 0.7, 0.5][tier]


static func _fill_uv(result: DishSpec) -> void:
	var tier: int = result.tier
	result.nutrients_small = 9 + tier
	result.nutrients_medium = 5
	result.nutrients_large = 3
	result.crystals = [1, 1, 2, 2, 3][tier]
	result.rivals = [1, 1, 1, 2, 2][tier]
	result.rival_radius = 6.5
	result.rival_growth = [0.8, 0.8, 1.0, 1.8, 2.2][tier]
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
	result.strain_drops = [0, 1, 1, 2, 2][tier]
	result.answer = 0.3


## Food and rivals that all later dishes share.
static func _fill_late(result: DishSpec) -> void:
	var tier: int = result.tier
	result.nutrients_small = 10 + tier
	result.nutrients_medium = 6
	result.nutrients_large = 3
	result.crystals = [1, 2, 2, 3, 3][tier]
	result.rivals = [0, 1, 1, 1, 2][tier]
	result.rival_radius = 6.5
	result.rival_growth = [0.0, 0.8, 1.0, 1.8, 2.2][tier]
	result.rival_bite = 0.14
	result.goal = 0.9
	result.strain_drops = [1, 1, 2, 2, 3][tier]
	result.answer = 0.8
	result.gel = [1.0, 0.8, 0.6, 0.48, 0.36][tier]


static func _fill_cold(result: DishSpec) -> void:
	var tier: int = result.tier
	_fill_late(result)
	result.strange_ground = 0.1
	result.cold = 0.68
	result.coil_radius = [36.0, 35.0, 34.0, 32.0, 30.0][tier]
	result.ice_growth = [0.0, 1.6, 2.4, 3.2, 4.0][tier]
	result.ice_seeds = [0, 2, 3, 3, 5][tier]


static func _fill_reactor(result: DishSpec) -> void:
	var tier: int = result.tier
	_fill_late(result)
	result.strange_ground = 0.0
	result.antibiotics = 1
	result.antibiotic_radius = 7.0
	result.stream = [0.16, 0.18, 0.2, 0.22, 0.24][tier]
	result.feed_period = 150
	result.swimmers = [2, 3, 4, 6, 8][tier]
	result.swimmer_bite = 0.5
	result.pump_period = 0 if tier < 4 else 360


static func _fill_blood(result: DishSpec) -> void:
	var tier: int = result.tier
	_fill_late(result)
	result.strange_ground = 0.03
	result.virus_period = [330, 300, 270, 240, 210][tier]
	result.virus_reach = [16, 20, 24, 28, 32][tier]


static func _fill_lab(result: DishSpec) -> void:
	var tier: int = result.tier
	_fill_late(result)
	result.strange_ground = 0.03
	result.rivals = 1
	result.rival_growth = 1.6
	# This dish shows nearly everything from the first run on. The colony grows into it, so
	# every run gets a little further instead of balancing on the edge of the goal.
	result.gel = 0.48
	result.strain_drops = 2
	# The machines take turns (LabShifts), so each of them is as strong as in its own dish.
	result.shades = 2
	result.uv_lamps = 1
	result.uv_width = [0.86, 0.88, 0.9, 0.92, 0.94][tier]
	result.uv_speed = 0.011
	result.uv_burn = 330.0
	result.cold = 0.6
	result.coil_radius = 38.0
	result.ice_growth = [5.2, 5.4, 5.6, 5.8, 6.0][tier]
	result.ice_seeds = 2
	result.virus_period = [122, 119, 116, 113, 110][tier]
	result.virus_reach = [18, 19, 20, 21, 22][tier]
	result.power_lines = 3
