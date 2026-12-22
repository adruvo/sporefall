class_name DishSpec
extends RefCounted
## What one dish contains at one threat tier. Built by DishDefs, consumed by DishLayout.

var dish: int = 0
var tier: int = 0
var nutrients_small: int = 6
var nutrients_medium: int = 2
var nutrients_large: int = 0
var crystals: int = 0
var rivals: int = 0
var rival_radius: float = 5.0
## Rival cells grown per tick, for all colonies together.
var rival_growth: float = 0.0
## Chance per grown rival cell that it eats a mycelium cell instead of bare agar.
var rival_bite: float = 0.0
## Resistant strains the lab drops on a strong colony during a run.
var strain_drops: int = 0
## What the gel is worth to a mat that is led, 1 for a rich one. Hard tiers are thin.
var gel: float = 1.0
## How much the enemy of the dish speeds up by the time the dish is full, 0 for not at all.
var answer: float = 0.0
var antibiotics: int = 0
var antibiotic_radius: float = 9.0
## Plates that throw a shadow the lamp cannot reach into.
var shades: int = 0
var shade_radius: float = 8.0
## Food that opens only in lamp light.
var blooms: int = 0
## Ticks between two flash marks, 0 for none.
var flash_period: int = 0
## Rivals that feed on the light: fast under a lamp, slow in the dark.
var light_rivals: bool = false
## Rotating lamp wedges. 0 width means no lamp in this dish.
var uv_lamps: int = 1
var uv_width: float = 0.0
var uv_speed: float = 0.0
var uv_burn: float = 0.0
## Share of its growth a colony keeps on this gel before it got used to it, 1 for all.
var strange_ground: float = 1.0
## Share of the growth that is lost away from a warm coil, 0 for a dish without cold.
var cold: float = 0.0
var coils: int = 3
var coil_radius: float = 34.0
## Ticks one coil stays warm.
var coil_ticks: int = 240
## Ice cells grown per tick, new crystals per wave and ticks between two waves.
var ice_growth: float = 0.0
var ice_seeds: int = 0
var ice_period: int = 150
## Cells per tick the medium moves at its fastest, 0 for a dish that stands still.
var stream: float = 0.0
## Ticks between two turns of the pump, 0 for never.
var pump_period: int = 0
## Ticks between two drops of new food, 0 for none.
var feed_period: int = 0
var swimmers: int = 0
var swimmer_bite: float = 0.2
## Ticks until a dead swimmer is replaced.
var swimmer_rest: int = 260
## Ticks between two injections, 0 for a dish without a virus, and how many cells it runs.
var virus_period: int = 0
var virus_reach: int = 24
## Machines of the last dish that hang on a power line.
var power_lines: int = 0
## Cells per tick that the poison of the longest last stand kills.
var poison: float = 28.0
## Coverage share at which the dish counts as consumed.
var goal: float = 0.9
