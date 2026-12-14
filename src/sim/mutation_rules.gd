class_name MutationRules
extends RefCounted
## Rules of the mutation web: what a node costs, when it can be bought, and what the owned
## levels do to a run.

## One knob for the whole economy: every price in MutationDefs is multiplied by this.
const COST_SCALE: float = 3.2
## The outer rings of the dish 1 web cost this much more per ring, so the first picks stay
## cheap. The nodes of later dishes have one flat factor instead.
const RING_COST: float = 1.7
const LATER_DISH_COST: float = 0.75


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


## True when the node may be shown and bought at all in the current progress.
static func is_unlocked(def: MutationDef, levels: Dictionary[String, int], top_dish: int) -> bool:
	return top_dish >= def.dish_required and is_reachable(def, levels)


static func can_buy(
	def: MutationDef, levels: Dictionary[String, int], biomass: int, top_dish: int
) -> bool:
	var owned: int = level_of(levels, def.id)
	if owned >= def.max_level or not is_unlocked(def, levels, top_dish):
		return false
	return biomass >= cost_of(def, owned)


## The cheapest level that can be grown next, affordable or not. Null when all is grown.
static func cheapest(levels: Dictionary[String, int], top_dish: int) -> MutationDef:
	var best: MutationDef = null
	var best_cost: int = 0
	for def: MutationDef in MutationDefs.all():
		var cost: int = cost_of(def, level_of(levels, def.id))
		if cost <= 0 or not is_unlocked(def, levels, top_dish):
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


## The numbers and rules of a run for a set of owned levels.
static func params(levels: Dictionary[String, int]) -> RunParams:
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
	return p
