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
## Rotating lamp wedge. 0 width means no lamp in this dish.
var uv_width: float = 0.0
var uv_speed: float = 0.0
var uv_burn: float = 0.0
## Coverage share at which the dish counts as consumed.
var goal: float = 0.9
