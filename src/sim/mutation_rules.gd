class_name MutationRules
extends RefCounted
## Rules of the mutation web: what a node costs, when it can be bought, and what the owned
## levels do to a run.

## One knob for the whole economy: every price in MutationDefs is multiplied by this.
const COST_SCALE: float = 3.2
## The outer rings of the dish 1 web cost this much more per ring, so the first picks stay
## cheap. The nodes of later dishes have one flat factor instead.
const RING_COST: float = 1.7
const LATER_DISH_COST: float = 0.8


static func level_of(levels: Dictionary[String, int], id: String) -> int:
	var level: int = levels.get(id, 0)
	return level


## Price of the next level, 0 when the node is at its top level.
static func cost_of(def: MutationDef, owned_level: int) -> int:
	if owned_level >= def.max_level:
		return 0
	var outer: float = pow(RING_COST, def.ring - 1.0) if def.dish_required == 0 else LATER_DISH_COST
	return roundi(COST_SCALE * outer * float(def.cost) * pow(def.growth, float(owned_level)))


## A node is reachable when it needs no neighbor or one of its neighbors is owned.
static func is_reachable(def: MutationDef, levels: Dictionary[String, int]) -> bool:
	if def.links.is_empty():
		return true
	for link: String in def.links:
		if level_of(levels, link) > 0:
			return true
	return false


## True when the colony grew the other side of this fork.
static func is_blocked(def: MutationDef, levels: Dictionary[String, int]) -> bool:
	return def.is_fork() and level_of(levels, def.other_side) > 0


## True when the node may be shown and bought at all in the current progress.
static func is_unlocked(def: MutationDef, levels: Dictionary[String, int], top_dish: int) -> bool:
	return top_dish >= def.dish_required and is_reachable(def, levels)


static func can_buy(
	def: MutationDef, levels: Dictionary[String, int], biomass: int, top_dish: int
) -> bool:
	var owned: int = level_of(levels, def.id)
	if owned >= def.max_level or not is_unlocked(def, levels, top_dish):
		return false
	if is_blocked(def, levels):
		return false
	return biomass >= cost_of(def, owned)


## The cheapest level that can be grown next, affordable or not. Null when all is grown.
static func cheapest(levels: Dictionary[String, int], top_dish: int) -> MutationDef:
	var best: MutationDef = null
	var best_cost: int = 0
	for def: MutationDef in MutationDefs.all():
		var cost: int = cost_of(def, level_of(levels, def.id))
		if cost <= 0 or is_blocked(def, levels) or not is_unlocked(def, levels, top_dish):
			continue
		if best == null or cost < best_cost:
			best = def
			best_cost = cost
	return best


## Short text of the total effect at a level, for example "+50%", "+10" or "+5 s".
static func effect_text(def: MutationDef, level: int) -> String:
	var total: float = def.step * float(level)
	match def.unit:
		MutationDef.Unit.PERCENT:
			return "+%d%%" % roundi(total)
		MutationDef.Unit.COUNT:
			return "+%d" % roundi(total)
		MutationDef.Unit.SECONDS:
			return "+%d s" % roundi(total)
	return ""


## The numbers and rules of a run for a set of owned levels. dish_runs are the runs played so
## far, by dish.
static func params(
	levels: Dictionary[String, int], dish_runs: PackedInt32Array = PackedInt32Array()
) -> RunParams:
	var p: RunParams = RunParams.new()
	p.tip_life *= 1.0 + 0.35 * float(level_of(levels, "vigor"))
	p.max_tips += level_of(levels, "vigor")
	p.tip_speed *= 1.0 + 0.12 * float(level_of(levels, "pace"))
	var dense: float = float(level_of(levels, "dense"))
	p.spread_base += 0.5 * dense
	p.spread_per_thousand *= 1.0 + 0.3 * dense
	p.max_tips += 5 * level_of(levels, "tips")
	if level_of(levels, "fork") > 0:
		p.branch_angle = 0.4
		p.branch_life_share = 0.95
		p.branch_chance *= 2.0
		p.max_tips += 8
	if level_of(levels, "mat") > 0:
		p.spread_per_thousand *= 1.8
		p.spread_cap *= 1.5
	p.nutrient_mult = 1.0 + 0.3 * float(level_of(levels, "appetite"))
	p.rule_chemotaxis = level_of(levels, "sense") > 0
	p.nutrient_sprouts += 2 * level_of(levels, "sprout")
	p.sprout_patch = 2.5 * float(level_of(levels, "sprout"))
	var combo: float = float(level_of(levels, "combo"))
	p.combo_window += int(30.0 * combo)
	p.combo_step += 0.15 * combo
	p.rule_chain = level_of(levels, "chain") > 0
	p.extra_nutrients = 3 * level_of(levels, "rich")
	p.burst_spores += level_of(levels, "burst")
	p.burst_range *= 1.0 + 0.3 * float(level_of(levels, "range"))
	p.burst_cooldown = int(
		float(p.burst_cooldown) * (1.0 - 0.3 * float(level_of(levels, "cooldown")))
	)
	p.burst_keep = 0.5 * float(level_of(levels, "cooldown"))
	p.rule_jump = level_of(levels, "jump") > 0
	p.rule_twin = level_of(levels, "twin") > 0
	p.attack_power *= 1.0 + 0.6 * float(level_of(levels, "enzymes"))
	p.bounty_mult = 1.0 + 0.5 * float(level_of(levels, "bounty"))
	p.rule_toxin = level_of(levels, "toxin") > 0
	p.rule_symbiosis = level_of(levels, "symbiosis") > 0
	p.rule_resist = level_of(levels, "resist") > 0
	p.energy_max += 30.0 * float(level_of(levels, "energy"))
	p.food_energy += 4.0 * float(level_of(levels, "energy"))
	var pull: float = float(level_of(levels, "pull"))
	p.steer_turn *= 1.0 + 0.35 * pull
	p.steer_radius *= 1.0 + 0.2 * pull
	p.steer_boost *= 1.0 + 0.15 * pull
	p.steer_spread += 0.15 * pull
	p.energy_regen *= 1.0 + 0.5 * float(level_of(levels, "regen"))
	var cut: float = float(level_of(levels, "cut"))
	p.prune_feed = 1.0 + 0.5 * cut
	p.prune_energy *= 1.0 + 0.5 * cut
	p.run_ticks += 5 * DishSim.TICKS_PER_SECOND * level_of(levels, "time")
	p.rule_dark = level_of(levels, "dark") > 0
	p.uv_resist = 0.3 * float(level_of(levels, "melanin"))
	p.rule_photo = level_of(levels, "photo") > 0
	p.rule_ash = level_of(levels, "ash") > 0
	p.rule_capacitor = level_of(levels, "capacitor") > 0
	p.bloom_mult = 1.0 + 0.6 * float(level_of(levels, "nectar"))
	p.bloom_ticks = 2 * DishSim.TICKS_PER_SECOND * level_of(levels, "noon")
	p.shade_width = 1.0 + 0.4 * float(level_of(levels, "umbra"))
	p.lamp_width = 1.0 - 0.15 * float(level_of(levels, "lens"))
	for dish: int in DishDefs.DISH_COUNT:
		var runs: int = dish_runs[dish] if dish < dish_runs.size() else 0
		p.adapted.append(adaptation(levels, dish, runs))
	_late_params(p, levels)
	_fork_params(p, levels)
	return p


## How used a colony is to the ground of a dish, 0 to 1: the share of grown levels on the
## page of that dish. In the lab half of it comes with the runs themselves: there every run gets a
## little further, lucky or not.
static func adaptation(levels: Dictionary[String, int], dish: int, runs: int = 0) -> float:
	var grown: int = 0
	var total: int = 0
	for def: MutationDef in MutationDefs.all():
		if def.dish_required == dish:
			grown += mini(level_of(levels, def.id), def.max_level)
			total += def.max_level
	var bred: float = float(grown) / float(maxi(total, 1)) * (1.0 - DishDefs.PRACTICE[dish])
	return bred + DishDefs.PRACTICE[dish] * minf(float(runs) / float(DishDefs.PRACTICE_RUNS), 1.0)


static func _late_params(p: RunParams, levels: Dictionary[String, int]) -> void:
	p.cold_share = 1.0 - 0.22 * float(level_of(levels, "antifreeze"))
	p.coil_radius = 1.0 + 0.18 * float(level_of(levels, "ember"))
	p.shatter = 1.0 + 0.5 * float(level_of(levels, "icebreaker"))
	p.rule_furnace = level_of(levels, "furnace") > 0
	p.rule_old_wood = level_of(levels, "oldwood") > 0
	p.drift = 1.0 - 0.35 * float(level_of(levels, "anchor"))
	p.slipstream = 0.5 * float(level_of(levels, "slipstream"))
	p.catch_reach = 4.0 if level_of(levels, "sticky") > 0 else 0.0
	p.rule_barbs = level_of(levels, "barbs") > 0
	p.graze_share = 1.0 - 0.25 * float(level_of(levels, "mucus"))
	p.virus_delay = 1.0 + 0.4 * float(level_of(levels, "septa"))
	p.scab_ticks += 2 * DishSim.TICKS_PER_SECOND * level_of(levels, "scab")
	p.rule_memory = level_of(levels, "memory") > 0
	p.rule_apoptosis = level_of(levels, "apoptosis") > 0
	p.rule_fever = level_of(levels, "fever") > 0
	p.line_speed = 1.0 + 0.5 * float(level_of(levels, "corrosion"))
	p.line_ticks = 4 * DishSim.TICKS_PER_SECOND * level_of(levels, "adrenaline")
	p.rule_legion = level_of(levels, "legion") > 0


## Every side of a fork is made for another hand: what wakes the mat with one side leaves it
## cold with the other. Runner, glutton and shepherd want to be pulled, cushion and reaper to be
## let go and cut, hoarder and cloud to be burst all the time, the mortar now and then. The
## parasite lives from answered blows, the fortress sits them out
## (tools/late_probe.gd -- --hands).
static func _fork_params(p: RunParams, levels: Dictionary[String, int]) -> void:
	if level_of(levels, "runner") > 0:
		p.look_edge = 1.0
		p.tip_speed *= 1.6
		p.steer_boost *= 1.45
		p.tip_life *= 1.35
		p.max_tips = roundi(float(p.max_tips) * 1.4)
		p.pull_top = 1.0
		p.rule_trail = true
		p.spread_per_thousand *= 0.5
		p.steer_spread *= 2.8
		p.hands_off = 1.05
	elif level_of(levels, "cushion") > 0:
		p.look_edge = -1.0
		p.spread_per_thousand *= 1.55
		p.spread_cap *= 1.15
		p.hands_off = 2.3
		p.steer_spread *= 0.6
		p.calm_rate *= 2.4
		p.pull_top = 0.35
		p.heal_time = 0.45
		p.tip_speed *= 0.7
		p.max_tips = roundi(float(p.max_tips) * 0.33)
	if level_of(levels, "hoarder") > 0:
		p.nutrient_mult *= 1.5
		p.nutrient_sprouts = 0
		p.rule_store = true
	elif level_of(levels, "glutton") > 0:
		p.nutrient_mult *= 0.6
		p.food_surge = 240.0
	if level_of(levels, "mortar") > 0:
		p.rule_mortar = true
		p.burst_cooldown = roundi(float(p.burst_cooldown) * 8.0)
		p.stand_reload = 0.55
		p.burst_reach = 0.65
		p.hit_reload = 0.2
		p.burst_wake = 1.0
	elif level_of(levels, "cloud") > 0:
		p.burst_spores = roundi(float(p.burst_spores) * 2.0)
		p.burst_reach = 0.7
		p.pull_top *= 0.6
		p.burst_cooldown = roundi(float(p.burst_cooldown) * 0.35)
		p.burst_wake = 1.0
		p.spore_patch = 3.0
		p.breath_ticks = 30
		p.burst_keep = 1.0 - (1.0 - p.burst_keep) * 0.55
	if level_of(levels, "parasite") > 0:
		p.look_skin = -1.0
		p.attack_power *= 2.2
		p.rival_energy = 0.6
		p.bite_share = 2.0
		p.kill_surge = 120.0
		p.kill_energy = 100.0
		p.parry_surge = 90.0
		p.parry_ring = 20.0
	elif level_of(levels, "fortress") > 0:
		p.look_skin = 1.0
		p.attack_power *= 0.8
		p.bite_share = 0.15
		p.graze_share *= 0.1
		p.virus_delay *= 3.0
		p.virus_share = 0.5
		p.ice_share = 0.3
		p.uv_resist = 1.0 - (1.0 - p.uv_resist) * 0.5
		p.stand_slack = 0.06
		p.scorch_keep = 0.8
	if level_of(levels, "shepherd") > 0:
		p.steer_cost *= 0.4
		p.steer_radius = DishGrid.RADIUS * 2.0
		p.steer_turn *= 1.4
		p.steer_spread *= 1.35
		p.pull_top = 1.0
		p.surge_length = 0.15
	elif level_of(levels, "reaper") > 0:
		p.steer_cost *= 1.8
		p.steer_spread *= 0.35
		p.blade = 2.4
		p.prune_energy *= 2.0
		p.surge_length = 2.8
		p.surge_wakes = true
		p.pull_top = minf(p.pull_top, 0.3)
