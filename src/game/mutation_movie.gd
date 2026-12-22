class_name MutationMovie
extends MovieHazards
## A small moving picture of what a mutation does: the same little scene twice, above as the
## colony is now and below with the mutation. Everything is drawn, nothing is simulated, so
## it shows exactly one idea and loops forever. A sealed page uses it to show its danger.

## Which scene plays for a mutation and how strong its lower half is.
const SCENES: Dictionary[String, StringName] = {
	"vigor": &"run_far",
	"pace": &"run_fast",
	"dense": &"thicken",
	"tips": &"many_tips",
	"fork": &"fork",
	"mat": &"thicken",
	"appetite": &"eat",
	"sense": &"smell",
	"sprout": &"sprout",
	"combo": &"chain",
	"chain": &"zap",
	"rich": &"rich",
	"burst": &"burst_more",
	"range": &"burst_far",
	"cooldown": &"recharge",
	"jump": &"jump",
	"twin": &"twin",
	"enzymes": &"chew",
	"bounty": &"bounty",
	"toxin": &"creep",
	"symbiosis": &"join",
	"resist": &"disc",
	"energy": &"tank",
	"pull": &"pull",
	"regen": &"refill",
	"cut": &"surge",
	"time": &"clock",
	"runner": &"run_fast",
	"cushion": &"thicken",
	"hoarder": &"eat",
	"glutton": &"surge_eat",
	"mortar": &"mortar",
	"cloud": &"cloud",
	"parasite": &"chew",
	"fortress": &"wall",
	"shepherd": &"pull",
	"reaper": &"wide_cut",
	"melanin": &"beam",
	"dark": &"night_run",
	"noon": &"bloom",
	"photo": &"photo",
	"ash": &"ash",
	"umbra": &"shade",
	"lens": &"narrow",
	"nectar": &"bloom_pay",
	"capacitor": &"flash",
	"antifreeze": &"cold_run",
	"ember": &"coil",
	"icebreaker": &"ice",
	"furnace": &"melt",
	"oldwood": &"bury",
	"anchor": &"drift",
	"mucus": &"graze",
	"sticky": &"catch",
	"slipstream": &"ride",
	"barbs": &"barbs",
	"septa": &"virus",
	"scab": &"scab",
	"memory": &"immune",
	"apoptosis": &"sick_pay",
	"fever": &"fever",
	"corrosion": &"socket",
	"adrenaline": &"socket_time",
	"legion": &"socket_spores",
}
const DANGERS: Array[StringName] = [&"eat", &"beam", &"bury", &"graze", &"virus", &"machines"]

var id: String = "":
	set(value):
		if id != value:
			id = value
			_time = 0.0
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if Juice.reduced_motion:
		# A still from the moment that says the most.
		if not is_equal_approx(_time, LOOP * 0.72):
			_time = LOOP * 0.72
			queue_redraw()
		return
	_time = fmod(_time + delta, LOOP)
	queue_redraw()


func scene() -> StringName:
	if sealed:
		return DANGERS[clampi(page, 0, DANGERS.size() - 1)]
	return SCENES.get(id, &"run_far")


func _draw() -> void:
	_life = Palette.mycelium(page)
	_hot = Palette.mycelium_hot(page)
	_t = clampf(_time / (LOOP - 0.5), 0.0, 1.0)
	var room: Rect2 = Rect2(Vector2.ZERO, size)
	var slide: StyleBoxFlat = StyleBoxFlat.new()
	slide.bg_color = Palette.agar(page).darkened(0.35)
	slide.border_color = Color(Palette.glass(page), 0.4)
	slide.set_border_width_all(2)
	slide.set_corner_radius_all(12)
	draw_style_box(slide, room)
	if sealed:
		_with = false
		# A flat strip in the middle: the scenes measure everything by the height of the lane.
		_lane = Rect2(16.0, size.y * 0.24, size.x - 32.0, size.y * 0.52)
		call(&"_scene_" + scene())
		return
	var half: float = size.y * 0.5
	draw_rect(Rect2(3.0, half, size.x - 6.0, half - 3.0), Color(_life, 0.07))
	draw_line(
		Vector2(12.0, half), Vector2(size.x - 12.0, half), Color(Palette.glass(page), 0.3), 2.0
	)
	for index: int in 2:
		_with = index == 1
		_lane = Rect2(72.0, half * float(index) + 10.0, size.x - 92.0, half - 20.0)
		_badge(Vector2(38.0, half * (float(index) + 0.5)))
		call(&"_scene_" + scene())


## Above an empty ring for the colony of now, below the sign of the mutation.
func _badge(at: Vector2) -> void:
	var def: MutationDef = MutationDefs.by_id(id)
	var ink: Color = Palette.arm(def.arm) if def != null else _life
	draw_circle(at, 24.0, Color(0.0, 0.0, 0.0, 0.45), true, -1.0, true)
	if _with:
		draw_arc(at, 24.0, 0.0, TAU, 40, ink, 3.0, true)
		MutationIcons.draw(self, id, at, 13.0, ink.lightened(0.25))
	else:
		draw_arc(at, 24.0, 0.0, TAU, 40, Palette.OUTLINE_BRIGHT, 2.0, true)
		draw_line(at - Vector2(8.0, 0.0), at + Vector2(8.0, 0.0), Palette.OUTLINE_BRIGHT, 3.0, true)
