class_name SaveProfile
extends RefCounted
## Typed access to the save data, so views never touch raw keys. Values read back from
## JSON are floats and may be broken by hand edits; every getter survives that.


static func biomass(data: Dictionary) -> int:
	return _int(data.get("biomass", 0))


static func total_biomass(data: Dictionary) -> int:
	return _int(data.get("total_biomass", 0))


static func runs(data: Dictionary) -> int:
	return _int(data.get("runs", 0))


static func current_dish(data: Dictionary) -> int:
	return clampi(_int(data.get("dish", 0)), 0, top_dish(data))


static func set_current_dish(data: Dictionary, dish: int) -> void:
	data["dish"] = clampi(dish, 0, top_dish(data))


## Owned mutation levels by id.
static func mutation_levels(data: Dictionary) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	var raw: Dictionary = _dict(data.get("mutations"))
	for key: Variant in raw:
		var level: int = _int(raw[key])
		if level > 0:
			result[str(key)] = level
	return result


static func mutation_level(data: Dictionary, id: String) -> int:
	return _int(_dict(data.get("mutations")).get(id, 0))


## Number of mutation levels owned in total.
static func mutation_count(data: Dictionary) -> int:
	var total: int = 0
	var levels: Dictionary[String, int] = mutation_levels(data)
	for id: String in levels:
		total += levels[id]
	return total


## Buys the next level of a node. False when it cannot be bought; nothing changes then.
static func buy_mutation(data: Dictionary, def: MutationDef) -> bool:
	var levels: Dictionary[String, int] = mutation_levels(data)
	if not MutationRules.can_buy(def, levels, biomass(data), top_dish(data)):
		return false
	var owned: int = MutationRules.level_of(levels, def.id)
	data["biomass"] = biomass(data) - MutationRules.cost_of(def, owned)
	var stored: Dictionary = _dict(data.get("mutations"))
	stored[def.id] = owned + 1
	data["mutations"] = stored
	return true


## Turns a fork to the side of this node. Free, but only once one side has been grown.
static func turn_fork(data: Dictionary, def: MutationDef) -> bool:
	if not MutationRules.is_blocked(def, mutation_levels(data)):
		return false
	var stored: Dictionary = _dict(data.get("mutations"))
	stored.erase(def.other_side)
	stored[def.id] = 1
	data["mutations"] = stored
	return true


static func dish_runs(data: Dictionary, dish: int) -> int:
	return _int(_dish(data, dish).get("runs", 0))


## Runs that count for getting used to a gel (MutationRules.adaptation).
static func practice(data: Dictionary, dish: int) -> int:
	return dish_runs(data, dish) + _int(_dish(data, dish).get("practice", 0))


static func practice_by_dish(data: Dictionary) -> PackedInt32Array:
	var played: PackedInt32Array = PackedInt32Array()
	for dish: int in DishDefs.DISH_COUNT:
		played.append(practice(data, dish))
	return played


## Best coverage reached on a dish, 0 to 1.
static func dish_best(data: Dictionary, dish: int) -> float:
	return clampf(_float(_dish(data, dish).get("best", 0.0)), 0.0, 1.0)


static func dish_consumed(data: Dictionary, dish: int) -> bool:
	var raw: Variant = _dish(data, dish).get("consumed", false)
	return raw is bool and raw == true


## Challenges of a dish that are done for good, one bit each.
static func dish_feats(data: Dictionary, dish: int) -> int:
	return _int(_dish(data, dish).get("feats", 0))


## Highest dish the player may play: the one after the last consumed dish.
static func top_dish(data: Dictionary) -> int:
	var top: int = 0
	while top < DishDefs.DISH_COUNT - 1 and dish_consumed(data, top):
		top += 1
	return top


static func record_biomass(data: Dictionary) -> int:
	return _int(_dict(data.get("records")).get("biomass", 0))


static func record_coverage(data: Dictionary) -> float:
	return clampf(_float(_dict(data.get("records")).get("coverage", 0.0)), 0.0, 1.0)


static func record_chain(data: Dictionary) -> int:
	return _int(_dict(data.get("records")).get("chain", 0))


static func record_kills(data: Dictionary) -> int:
	return _int(_dict(data.get("records")).get("kills", 0))


## Books a finished run: biomass, dish progress and records. Returns the names of the
## records that were beaten ("biomass", "coverage", "chain", "kills").
static func record_run(data: Dictionary, result: RunResult) -> PackedStringArray:
	var beaten: PackedStringArray = PackedStringArray()
	var earned: int = maxi(result.earned, 0)
	result.best_before = dish_best(data, result.dish)
	result.goal_reached = DishGoals.passed(result.best_before, result.coverage)
	result.goal_reward = DishGoals.reward(result.best_before, result.coverage)
	var paid: int = dish_feats(data, result.dish)
	result.new_feats = result.feats & ~paid
	result.feat_reward = 0
	for index: int in Feats.PER_DISH:
		if result.new_feats & (1 << index) != 0:
			result.feat_reward += Feats.reward(result.dish)
	var gained: int = earned + result.goal_reward + result.feat_reward
	data["biomass"] = biomass(data) + gained
	data["total_biomass"] = total_biomass(data) + gained
	data["runs"] = runs(data) + 1
	var dishes: Dictionary = _dict(data.get("dishes"))
	var dish: Dictionary = _dish(data, result.dish)
	dish["runs"] = _int(dish.get("runs", 0)) + 1
	dish["best"] = maxf(_float(dish.get("best", 0.0)), clampf(result.coverage, 0.0, 1.0))
	dish["feats"] = paid | result.feats
	if result.consumed:
		dish["consumed"] = true
	dishes[str(result.dish)] = dish
	data["dishes"] = dishes
	var records: Dictionary = _dict(data.get("records"))
	if earned > record_biomass(data):
		records["biomass"] = earned
		beaten.append("biomass")
	if result.coverage > record_coverage(data) + 0.0005:
		records["coverage"] = clampf(result.coverage, 0.0, 1.0)
		beaten.append("coverage")
	if result.best_chain > record_chain(data):
		records["chain"] = result.best_chain
		beaten.append("chain")
	if result.colonies_killed > record_kills(data):
		records["kills"] = result.colonies_killed
		beaten.append("kills")
	data["records"] = records
	return beaten


static func hint_seen(data: Dictionary, hint: String) -> bool:
	return _array(data.get("hints")).has(hint)


## Marks a hint as shown. Returns true when it was new.
static func mark_hint(data: Dictionary, hint: String) -> bool:
	var hints: Array = _array(data.get("hints"))
	if hints.has(hint):
		return false
	hints.append(hint)
	data["hints"] = hints
	return true


static func ending_seen(data: Dictionary) -> bool:
	var raw: Variant = data.get("ending_seen", false)
	return raw is bool and raw == true


static func set_ending_seen(data: Dictionary) -> void:
	data["ending_seen"] = true


## True when there is progress worth a "continue" instead of a first start.
static func has_progress(data: Dictionary) -> bool:
	return runs(data) > 0


static func _dish(data: Dictionary, dish: int) -> Dictionary:
	return _dict(_dict(data.get("dishes")).get(str(dish)))


static func _dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		var result: Dictionary = raw
		return result
	return {}


static func _array(raw: Variant) -> Array:
	if raw is Array:
		var result: Array = raw
		return result
	return []


static func _int(raw: Variant) -> int:
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0


static func _float(raw: Variant) -> float:
	if raw is int or raw is float:
		var number: float = raw
		return number
	return 0.0
