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


## The colony, the gel and the glass have their own colors in every dish: luminous teal on
## dark green agar first, then fluorescent lime on violet agar under the lamp.
static func mycelium(dish: int) -> Color:
	return Color("a4f23c") if dish == 1 else MYCELIUM


static func mycelium_hot(dish: int) -> Color:
	return Color("fbffd0") if dish == 1 else MYCELIUM_HOT


static func mycelium_deep(dish: int) -> Color:
	return Color("0f4a3c") if dish == 1 else Color("06404e")


static func agar(dish: int) -> Color:
	return Color("1a0d33") if dish == 1 else AGAR


static func room(dish: int) -> Color:
	return Color("2b1a55") if dish == 1 else BACKGROUND_GLOW


static func glass(dish: int) -> Color:
	return Color("b59cff") if dish == 1 else Color("8cd9d9")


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
