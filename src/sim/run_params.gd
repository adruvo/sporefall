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

var prune_feed: float = 1.0
var prune_energy: float = 0.35

var burst_spores: int = 3
var burst_radius: float = 5.0
var burst_range: float = 30.0
var burst_cooldown: int = 60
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
