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
## Coverage share at which the dish counts as consumed.
var goal: float = 0.9
