class_name Palette
extends RefCounted
## Colors used by code (theme builder, shaders, custom drawing): dark lab glass, luminous
## teal mycelium, amber nutrients, magenta rivals. Change the look of the game here, then
## run tools/build_theme.cmd to regenerate the theme resource.

const BACKGROUND_DEEP: Color = Color("020607")
const BACKGROUND: Color = Color("050d0f")
const BACKGROUND_GLOW: Color = Color("0d2c2c")
const SURFACE: Color = Color("091719")
const SURFACE_RAISED: Color = Color("0f2628")
const SURFACE_HOVER: Color = Color("17393a")
const OUTLINE: Color = Color("1d4544")
const OUTLINE_BRIGHT: Color = Color("3c8880")
const TEXT: Color = Color("e9fff8")
const TEXT_DIM: Color = Color("8db4ab")
const ACCENT: Color = Color("3ff2c0")
const ACCENT_BRIGHT: Color = Color("a5ffe4")
const ACCENT_TEXT: Color = Color("01150f")

const MYCELIUM: Color = Color("1fe0b0")
const MYCELIUM_HOT: Color = Color("dcfff0")
const AGAR: Color = Color("06171a")
const ANTIBIOTIC: Color = Color("9ad4ff")
const SYMBIONT: Color = Color("a987ff")
const LAMP: Color = Color("8a55ff")
const SPORE: Color = Color("f6ffd2")
const HEAT: Color = Color("ff8b3d")
const SICK: Color = Color("e6ff4a")
const ICE: Color = Color("d5f1ff")

## One entry per dish: agar plate, UV chamber, cold room, bioreactor, blood agar, the lab.
const DISH_MYCELIUM: PackedColorArray = [
	Color("1fe0b0"),
	Color("a4f23c"),
	Color("38b6ff"),
	Color("f2dcb0"),
	Color("4fe9e4"),
	Color("37f5a6"),
]
const DISH_HOT: PackedColorArray = [
	Color("dcfff0"),
	Color("fbffd0"),
	Color("e2f6ff"),
	Color("fffbee"),
	Color("eaffff"),
	Color("f0ffe4"),
]
const DISH_DEEP: PackedColorArray = [
	Color("06404e"),
	Color("0f4a3c"),
	Color("10306e"),
	Color("5a4433"),
	Color("0f4660"),
	Color("0a4a44"),
]
const DISH_AGAR: PackedColorArray = [
	Color("0a2c30"),
	Color("20103d"),
	Color("0c2036"),
	Color("0b3038"),
	Color("430a14"),
	Color("1d2026"),
]
const DISH_ROOM: PackedColorArray = [
	Color("7a4c2a"),
	Color("35276b"),
	Color("4a7590"),
	Color("7a5228"),
	Color("8a1524"),
	Color("6a6c50"),
]
## The light over the bench: a window, violet tubes, a cold hall, sodium, a theatre lamp,
## what is left of the emergency light.
const DISH_LIGHT: PackedColorArray = [
	Color("ffe2b0"),
	Color("a878ff"),
	Color("dff3ff"),
	Color("ffb45a"),
	Color("ffd8cc"),
	Color("d8ff9a"),
]
const DISH_GLASS: PackedColorArray = [
	Color("8cd9d9"),
	Color("b59cff"),
	Color("b4e2ff"),
	Color("9fe0d0"),
	Color("ffb0b4"),
	Color("ffe0b8"),
]

## Set by Settings. When on, meaning is never carried by red against green.
static var color_safe: bool = false


static func positive() -> Color:
	return Color("4cc9f0") if color_safe else Color("5fe39d")


static func negative() -> Color:
	return Color("f77f00") if color_safe else Color("ff6b6b")


## Nutrients and the biomass they give.
static func nutrient() -> Color:
	return Color("ffd166") if color_safe else Color("ffb648")


## Rival bacteria. Orange in the color-safe palette so it never sits close to the teal.
static func rival() -> Color:
	return Color("ff8a1e") if color_safe else Color("ff3d9a")


## The colony, the gel and the glass have their own colors in every dish.
static func mycelium(dish: int) -> Color:
	return DISH_MYCELIUM[clampi(dish, 0, DISH_MYCELIUM.size() - 1)]


static func mycelium_hot(dish: int) -> Color:
	return DISH_HOT[clampi(dish, 0, DISH_HOT.size() - 1)]


static func mycelium_deep(dish: int) -> Color:
	return DISH_DEEP[clampi(dish, 0, DISH_DEEP.size() - 1)]


static func agar(dish: int) -> Color:
	return DISH_AGAR[clampi(dish, 0, DISH_AGAR.size() - 1)]


static func room(dish: int) -> Color:
	return DISH_ROOM[clampi(dish, 0, DISH_ROOM.size() - 1)]


static func light(dish: int) -> Color:
	return DISH_LIGHT[clampi(dish, 0, DISH_LIGHT.size() - 1)]


static func glass(dish: int) -> Color:
	return DISH_GLASS[clampi(dish, 0, DISH_GLASS.size() - 1)]


## Color of one arm of the mutation web.
static func arm(index: int) -> Color:
	match index:
		0:
			return MYCELIUM
		1:
			return nutrient()
		2:
			return SPORE
		3:
			return rival()
	return Color("6fb8ff")
