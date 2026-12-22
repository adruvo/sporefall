class_name MutationIcons
extends RefCounted
## A small drawing for every node of the web, so it reads without text. Each one is a line of
## strokes in a square from -1 to 1:
## l = line through points, f = filled shape, c = disc (x y r), o = ring (x y r),
## a = arc (x y r from to, degrees clockwise from the right).

const STROKES: Dictionary[String, String] = {
	"vigor": "l 0 1 0 -.9; l -.45 -.4 0 -.9 .45 -.4; c 0 1 .2",
	"pace": "l -.8 .6 -.2 0 -.8 -.6; l -.1 .6 .5 0 -.1 -.6; l .5 .6 1 0 .5 -.6",
	"dense": "l -.9 -.6 .9 -.6; l -.9 -.2 .9 -.2; l -.9 .2 .9 .2; l -.9 .6 .9 .6",
	"tips": "l 0 1 -.9 -.6; l 0 1 -.45 -.9; l 0 1 0 -1; l 0 1 .45 -.9; l 0 1 .9 -.6",
	"fork": "l 0 1 0 .1 -.4 -1; l 0 .1 .4 -1; l 0 .1 0 -.7",
	"mat": "c 0 .1 .38; o 0 .1 .7; a 0 .1 1 200 340; a 0 .1 1 20 160",
	"appetite": "a 0 0 .85 35 325; l .7 -.5 0 0 .7 .5; c 1 0 .15",
	"sense": "c .65 -.5 .28; a .65 -.5 .6 90 200; a .65 -.5 .95 95 190; l -.9 .9 -.2 .3",
	"sprout":
	(
		"c 0 0 .3; l 0 -.4 0 -1; l .38 .1 .95 .3; "
		+ "l -.38 .1 -.95 .3; l .25 .35 .6 .85; l -.25 .35 -.6 .85"
	),
	"combo": "c -.75 .55 .18; c -.2 .2 .25; c .55 -.35 .38",
	"chain": "o -.55 .35 .4; o .55 -.35 .4; l -.22 .14 .22 -.14",
	"rich": "c -.5 -.5 .22; c .5 -.5 .22; c 0 0 .22; c -.5 .5 .22; c .5 .5 .22",
	"burst":
	"c 0 0 .3; c 0 -.8 .17; c .76 -.25 .17; " + "c .47 .65 .17; c -.47 .65 .17; c -.76 -.25 .17",
	"range": "a -.1 .9 1 185 300; c .55 .1 .2; l .4 -.05 .75 .3; c -.95 .8 .14",
	"cooldown": "a 0 0 .8 -60 220; l .1 -.95 .42 -.7 .1 -.4; c 0 0 .18",
	"jump": "a -.45 .4 .45 180 360; a .5 .4 .42 180 360; c .95 .45 .18; c -.9 .5 .12",
	"twin": "c -.55 0 .3; c .55 0 .3; l 0 -.9 0 -.4; l 0 -.15 0 .3; l 0 .5 0 .95",
	"enzymes": "f -.8 -.8 .1 -.8 -.35 -.1; f .8 -.8 .1 -.8 .35 -.1; o 0 .5 .42",
	"bounty": "o 0 .1 .7; l -.3 .1 -.05 .4 .4 -.2; l 0 -1 0 -.75",
	"toxin": "f 0 -1 .55 .1 .4 .65 0 .85 -.4 .65 -.55 .1; ",
	"symbiosis": "o -.32 0 .6; o .32 0 .6; c 0 0 .16",
	"resist": "l 0 -1 .8 -.6 .65 .35 0 1 -.65 .35 -.8 -.6 0 -1; l 0 -.45 0 .45; l -.4 0 .4 0",
	"energy": "f .2 -1 -.6 .15 -.05 .15 -.2 1 .6 -.2 .05 -.2",
	"pull": "l -.9 .8 -.2 .5 .3 -.1 .6 -.8; l .15 -.45 .62 -.85 .85 -.3; o -.6 -.5 .25",
	"regen":
	(
		"a 0 0 .85 20 170; a 0 0 .85 200 350; "
		+ "l .95 -.45 .82 -.1 .5 -.35; l -.95 .45 -.82 .1 -.5 .35"
	),
	"cut": "l -.7 -.9 .45 .5; l .7 -.9 -.45 .5; o -.6 .7 .27; o .6 .7 .27",
	"time": "l -.6 -.9 .6 -.9 -.6 .9 .6 .9 -.6 -.9; l -.75 -.9 .75 -.9; l -.75 .9 .75 .9",
	"runner":
	"l -1 .3 -.3 .3 .2 -.1 1 -.1; l .6 -.5 1 -.1 .6 .3; " + "l -1 .7 -.5 .7; l -.8 -.1 -.45 -.1",
	"cushion": "f -.9 .6 -.75 0 -.3 -.35 .3 -.35 .75 0 .9 .6; l -1 .85 1 .85",
	"hoarder": "l -.8 -.3 -.8 .8 .8 .8 .8 -.3; l -1 -.35 1 -.35; c 0 .25 .28; l 0 -.95 0 -.55",
	"glutton": "a 0 0 .85 0 180; l -.9 0 -.6 .3 -.3 0 0 .3 .3 0 .6 .3 .9 0; c 0 -.55 .25",
	"mortar": "c .35 -.45 .42; l -.9 .9 -.3 .25; l -.9 .35 -.6 .1; l -.35 .9 -.1 .65",
	"cloud":
	(
		"c -.6 -.5 .13; c 0 -.75 .13; c .6 -.5 .13; c -.8 .1 .13; c -.25 0 .13; "
		+ "c .3 -.05 .13; c .8 .15 .13; c -.5 .6 .13; c .05 .6 .13; c .55 .65 .13"
	),
	"parasite":
	(
		"o 0 .2 .45; l -.4 0 -.9 -.4; l .4 0 .9 -.4; "
		+ "l -.45 .35 -.95 .5; l .45 .35 .95 .5; l 0 -.25 0 -1"
	),
	"fortress":
	(
		"l -.9 .9 -.9 -.8 -.5 -.8 -.5 -.4 -.2 -.4 -.2 -.8 .2 -.8 .2 -.4 "
		+ ".5 -.4 .5 -.8 .9 -.8 .9 .9 -.9 .9"
	),
	"shepherd": "l -.2 1 -.2 -.4; a .15 -.4 .35 180 420; c .6 .6 .2; c .15 .75 .14",
	"reaper": "l -.6 1 .3 -.9; a -.05 -.25 .75 -70 35; l .22 -.95 .75 -.6 .58 .2",
	"melanin":
	(
		"o 0 0 .5; f -.35 -.35 .35 -.35 .5 0 .35 .35 -.35 .35 -.5 0; "
		+ "l 0 -1 0 -.7; l .7 -.7 .5 -.5; l -.7 -.7 -.5 -.5"
	),
	"dark": "a -.1 0 .85 50 310; a .4 0 .72 115 245",
	"noon": "o 0 0 .42; l 0 -1 0 -.65; l 0 1 0 .65; l -1 0 -.65 0; l 1 0 .65 0; l 0 -.2 0 0 .2 0",
	"photo":
	(
		"c -.45 -.45 .35; l -.1 -.1 .35 .35; "
		+ "l .3 -.1 .4 .4 -.1 .3; f .8 .3 .4 .95 .65 .85 .55 1.1 .95 .7 .7 .75"
	),
	"ash": "c 0 .6 .3; c -.5 0 .16; c .3 -.15 .2; c -.1 -.6 .13; c .5 -.8 .11; c -.65 -.7 .08",
	"umbra": "l -.7 -.6 .7 -.6; f -.7 -.4 .7 -.4 1 .8 -1 .8",
	"lens": "a -.75 0 1 -50 50; a .75 0 1 130 230; l -1 -.5 -.4 -.3; l -1 .5 -.4 .3; l .4 0 1 0",
	"nectar": "c 0 0 .25; o 0 -.6 .3; o .57 -.18 .3; o .35 .5 .3; o -.35 .5 .3; o -.57 -.18 .3",
	"capacitor": "l -1 0 -.2 0; l -.2 -.7 -.2 .7; l .2 -.7 .2 .7; l .2 0 1 0",
	"antifreeze": "l 0 -1 0 1; l -.87 -.5 .87 .5; l -.87 .5 .87 -.5; l -1 -1 1 1",
	"ember": "f 0 -1 .5 -.2 .55 .4 .3 .85 -.3 .85 -.55 .4 -.35 -.05 -.1 -.3; ",
	"icebreaker":
	(
		"l -.9 -.2 -.3 -.8 .5 -.7 .9 0 .5 .8 -.4 .8 -.9 -.2; "
		+ "l -.2 -.75 .1 -.1 -.2 .2 .15 .8; l .1 -.1 .85 .05"
	),
	"furnace":
	(
		"l -.8 .9 -.8 -.6 .8 -.6 .8 .9 -.8 .9; f 0 -.3 .4 .3 .2 .7 -.2 .7 -.4 .3; "
		+ "l -.5 -.95 -.5 -.65; l .5 -.95 .5 -.65"
	),
	"oldwood": "o 0 0 .9; o 0 0 .58; c 0 0 .24",
	"anchor": "o 0 -.7 .22; l 0 -.45 0 .9; a 0 .1 .8 10 170; l -.45 -.2 .45 -.2",
	"mucus": "a 0 .1 .8 180 360; l -.8 .1 -.8 .5 -.55 .8 -.3 .4 0 .9 .3 .4 .55 .8 .8 .5 .8 .1",
	"sticky": "l -1 .6 -.3 .1 .25 .2; c .6 .1 .3; l -.3 .1 -.1 -.6; c .1 -.75 .2",
	"slipstream":
	(
		"l -1 -.5 -.4 -.7 .2 -.5 .9 -.7; l -1 0 -.4 -.2 .2 0 1 -.2; "
		+ "l -1 .5 -.4 .3 .2 .5 .9 .3; l .65 -.5 1 -.2 .75 .1"
	),
	"barbs":
	"l -1 .4 1 -.4; l -.5 -.3 -.5 .7; " + "l -.75 .05 -.25 .45; l .5 -.7 .5 .3; l .25 -.45 .75 .05",
	"septa":
	"l -1 -.45 1 -.45; l -1 .45 1 .45; " + "l -.5 -.45 -.5 .45; l 0 -.45 0 .45; l .5 -.45 .5 .45",
	"scab": "l -.9 .9 .9 -.9; l -.55 .1 -.1 .55; l -.2 -.25 .25 .2; l .15 -.6 .6 -.15",
	"memory": "o 0 -.15 .75; l -.35 -.15 -.05 .15 .4 -.4; l -.3 .65 -.3 1; l .3 .65 .3 1",
	"apoptosis":
	(
		"o 0 0 .35; l -.5 -.5 -.95 -.95; l .5 -.5 .95 -.95; "
		+ "l -.5 .5 -.95 .95; l .5 .5 .95 .95; c 0 0 .12"
	),
	"fever":
	(
		"l -.2 .3 -.2 -.9 .2 -.9 .2 .3; c 0 .6 .4; "
		+ "l 0 .5 0 -.4; l .45 -.6 .75 -.6; l .45 -.2 .75 -.2"
	),
	"corrosion":
	(
		"l -1 .3 -.35 .3; l .35 .3 1 .3; c -.25 .45 .1; "
		+ "c .2 .15 .1; f 0 -1 .22 -.5 0 -.3 -.22 -.5; c 0 .6 .08"
	),
	"adrenaline": "l -1 .1 -.5 .1 -.25 -.7 .1 .8 .35 .1 1 .1",
	"legion": "c 0 -.7 .2; c -.35 -.15 .2; c .35 -.15 .2; c -.7 .45 .2; c 0 .45 .2; c .7 .45 .2"
}

static var _parsed: Dictionary[String, Array] = {}


## Draws the icon of a node around a point.
static func draw(on: CanvasItem, id: String, at: Vector2, reach: float, ink: Color) -> void:
	var width: float = maxf(reach * 0.17, 2.5)
	for stroke: PackedFloat32Array in _strokes(id):
		var points: PackedVector2Array = PackedVector2Array()
		var kind: int = int(stroke[0])
		if kind == 0 or kind == 1:
			for index: int in range(1, stroke.size() - 1, 2):
				points.append(at + Vector2(stroke[index], stroke[index + 1]) * reach)
		match kind:
			0:
				on.draw_polyline(points, ink, width, true)
			1:
				on.draw_colored_polygon(points, ink)
			2:
				var middle: Vector2 = at + Vector2(stroke[1], stroke[2]) * reach
				on.draw_circle(middle, stroke[3] * reach, ink, true, -1.0, true)
			3:
				var center: Vector2 = at + Vector2(stroke[1], stroke[2]) * reach
				on.draw_arc(center, stroke[3] * reach, 0.0, TAU, 32, ink, width, true)
			4:
				var focus: Vector2 = at + Vector2(stroke[1], stroke[2]) * reach
				var from: float = deg_to_rad(stroke[4])
				var to: float = deg_to_rad(stroke[5])
				on.draw_arc(focus, stroke[3] * reach, from, to, 28, ink, width, true)


## Kind of stroke first, then its numbers.
static func _strokes(id: String) -> Array:
	if _parsed.has(id):
		return _parsed[id]
	var result: Array = []
	var source: String = STROKES.get(id, "c 0 0 .4")
	for part: String in source.split(";", false):
		var words: PackedStringArray = part.strip_edges().split(" ", false)
		if words.is_empty():
			continue
		var stroke: PackedFloat32Array = PackedFloat32Array(["lfcoa".find(words[0])])
		for word: String in words.slice(1):
			stroke.append(word.to_float())
		result.append(stroke)
	_parsed[id] = result
	return result
