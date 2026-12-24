class_name RunParams
extends RefCounted
## Every number and rule switch of one run. MutationRules fills it from the owned
## mutations; the sim only reads it. Speeds are in cells per tick, times in ticks.

var run_ticks: int = 35 * DishSim.TICKS_PER_SECOND

var tip_speed: float = 0.30
var tip_life: float = 110.0
var max_tips: int = 14
var branch_chance: float = 0.05
var branch_angle: float = 1.0
var branch_life_share: float = 0.7
var wander: float = 0.16

## Mat growth: cells per tick = spread_base + spread_per_thousand * (cells / 1000).
var spread_base: float = 0.5
var spread_per_thousand: float = 0.36
var spread_cap: float = 60.0

## Cells per tick a mat grows while nobody leads it (Drive).
var calm_rate: float = 3.5

var energy_max: float = 100.0
var energy_regen: float = 0.18
## Energy from one eaten nutrient.
var food_energy: float = 8.0
var steer_cost: float = 0.8
var steer_turn: float = 0.16
var steer_radius: float = 70.0
var steer_boost: float = 1.5
## How much faster the whole mat thickens while the player pulls.
var steer_spread: float = 1.2
## How awake pulling alone keeps the mat (Drive).
var pull_top: float = Drive.PULL_TOP
## How awake a burst makes the mat, and how much faster it thickens while nobody pulls.
var burst_wake: float = Drive.BURST_LEVEL
var hands_off: float = 1.0

var prune_feed: float = 1.0
var prune_energy: float = 0.35

var burst_spores: int = 3
var burst_radius: float = 5.0
var burst_range: float = 30.0
var burst_cooldown: int = 60
## Share of that wait after a burst that hit a mark, a strain, a store or a blow of the dish.
var hit_reload: float = 1.0
## Ticks for which the rhythm of a cloud holds after a burst (BurstTempo), 0 for none.
var breath_ticks: int = 0
## Share of the burst patch that survives.
var burst_keep: float = 0.0
var spore_tip_life: float = 0.8

var nutrient_mult: float = 1.0
var nutrient_sprouts: int = 2
## How far fresh growth spills over the edge of an eaten nutrient.
var sprout_patch: float = 0.0
var combo_window: int = 75
var combo_step: float = 0.2
var extra_nutrients: int = 0

var attack_power: float = 0.12
var bounty_mult: float = 1.0

var uv_resist: float = 0.0
## Share of the lamp wedge that is left, and how much wider a plate's shadow is.
var lamp_width: float = 1.0
var shade_width: float = 1.0
var bloom_mult: float = 1.0
## Ticks a sun bloom stays open longer.
var bloom_ticks: int = 0

## Cold room: share of the cold that is felt, size of the warm circles, reach of a burst
## against ice.
var cold_share: float = 1.0
var coil_radius: float = 1.0
var shatter: float = 1.0
## Bioreactor: share of the current that moves a tip, speed along the current, how far food
## is caught from, and how much of a swimmer's bite gets through.
var drift: float = 1.0
var slipstream: float = 0.0
var catch_reach: float = 0.0
var graze_share: float = 1.0
## Blood agar: how much longer the virus takes for a step, how long a cut stays closed.
var virus_delay: float = 1.0
var scab_ticks: int = 120
## The lab: how fast a line is eaten through, ticks won with each.
var line_speed: float = 1.0
var line_ticks: int = 0

## 0 to 1 by dish: how used the colony is to the ground there. Every level on the page of a
## dish counts.
var adapted: PackedFloat32Array = PackedFloat32Array()

## Forks of the web.
var blade: float = 1.0
var surge_length: float = 1.0
## The mat stays wide awake as long as the surge of a cut runs.
var surge_wakes: bool = false
var spore_patch: float = 3.0
var burst_reach: float = 1.0
var bite_share: float = 1.0
## Share of the ice and of the virus that gets into the mat.
var ice_share: float = 1.0
var virus_share: float = 1.0
var rival_energy: float = 0.0
## Ticks of surge that every eaten nutrient starts.
var food_surge: float = 0.0
## Ticks of surge and the energy that a dissolved rival gives on top.
var kill_surge: float = 0.0
var kill_energy: float = 0.0
## Ticks of surge that an answered blow of the last stand starts.
var parry_surge: float = 0.0
## Ticks an answered blow closes the ring on top, and the ground that may be lost on top.
var parry_ring: float = 0.0
var stand_slack: float = 0.0
## Share of the reload that a miss costs during the last stand.
var stand_reload: float = 1.0
## Share of the time that a wound of the last stand stays bare.
var heal_time: float = 1.0
## Share of the mat that withstands a wound of the last stand.
var scorch_keep: float = 0.0

## Rule switches. Each one changes how the colony behaves, not only a number.
var rule_chemotaxis: bool = false
var rule_chain: bool = false
var rule_jump: bool = false
var rule_twin: bool = false
var rule_toxin: bool = false
var rule_resist: bool = false
var rule_symbiosis: bool = false
var rule_dark: bool = false
var rule_photo: bool = false
var rule_ash: bool = false
var rule_capacitor: bool = false
var rule_furnace: bool = false
var rule_old_wood: bool = false
var rule_barbs: bool = false
var rule_memory: bool = false
var rule_apoptosis: bool = false
var rule_fever: bool = false
var rule_legion: bool = false
var rule_mortar: bool = false
var rule_trail: bool = false
## How the colony looks, no rule reads it. Edge: 1 for a ragged net, -1 for a plump cushion.
## Skin: 1 for armor plates, -1 for thorns.
var look_edge: float = 0.0
var look_skin: float = 0.0
var rule_store: bool = false


## The same colony on ground it is not used to. The mat suffers in full (MatSpread); tips
## keep most of their speed, so a new dish never feels stuck, but they are fewer and tire
## sooner, and spores root as smaller patches.
func weakened(vitality: float) -> RunParams:
	var weak: RunParams = RunParams.new()
	for property: Dictionary in get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var key: String = property["name"]
			weak.set(key, get(key))
	weak.tip_speed *= lerpf(0.7, 1.0, vitality)
	weak.tip_life *= lerpf(0.4, 1.0, vitality)
	weak.max_tips = roundi(float(max_tips) * lerpf(0.35, 1.0, vitality))
	weak.nutrient_sprouts = roundi(float(nutrient_sprouts) * lerpf(0.35, 1.0, vitality))
	weak.sprout_patch *= vitality
	weak.spore_patch *= lerpf(0.6, 1.0, vitality)
	weak.burst_cooldown = roundi(float(burst_cooldown) * lerpf(2.5, 1.0, vitality))
	return weak


## Ticks until the next burst, after one that hit something or nothing. In the last stand a miss
## is forgiven sooner.
func cooldown_after(hits: int, in_stand: bool = false) -> int:
	if hits > 0:
		return roundi(float(burst_cooldown) * hit_reload)
	return roundi(float(burst_cooldown) * (stand_reload if in_stand else 1.0))
