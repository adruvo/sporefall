extends GdUnitTestSuite
## The end of every dish: a colony with everything it can grow, on the hardest tier. Leading
## it has to matter, and no side of a fork may be the right answer everywhere.

const SEEDS: int = 5
const FORK_SEEDS: int = 16
## A dish in which each side takes the dish sooner than the other one.
## Measured with tools/late_probe.gd -- --forks. The hoarder is there for the biomass.
const HOME: Dictionary[String, int] = {
	"runner": DishDefs.DISH_COLD,
	"cushion": DishDefs.DISH_UV,
	"glutton": DishDefs.DISH_COLD,
	"mortar": DishDefs.DISH_UV,
	"cloud": DishDefs.DISH_COLD,
	"parasite": DishDefs.DISH_AGAR,
	"fortress": DishDefs.DISH_UV,
	"shepherd": DishDefs.DISH_UV,
	"reaper": DishDefs.DISH_COLD,
}

## What gives a side away, and how many times more of it than its other side has.
const TELLS: Dictionary[String, Dictionary] = {
	"runner": {LateRun.Score.TIPS: 1.8, LateRun.Score.EDGE: 1.2},
	"glutton": {LateRun.Score.SURGED: 1.1},
	"hoarder": {LateRun.Score.BIOMASS: 1.4},
	"cloud": {LateRun.Score.SPORES: 2.0},
	"shepherd": {LateRun.Score.SURGES: 1.8},
}

var _known: Dictionary[String, PackedFloat32Array] = {}


func _score(side: String, dish: int) -> PackedFloat32Array:
	var levels: Dictionary[String, int] = LateRun.levels(dish, {side: 1})
	# The first sides are what a colony without a wish grows: one measurement for all.
	var key: String = "%d %s" % [dish, levels.keys()]
	if not _known.has(key):
		_known[key] = LateRun.average(dish, {side: 1}, BotPlayer.Style.ACTIVE, FORK_SEEDS)
	return _known[key]


func test_a_late_colony_owns_every_node_and_one_side_of_each_fork() -> void:
	var levels: Dictionary[String, int] = LateRun.levels(DishDefs.DISH_LAB, {"cloud": 1})
	assert_bool(levels.has("cloud")).is_true()
	assert_bool(levels.has("mortar")).is_false()
	assert_bool(levels.has("runner")).is_true()
	assert_bool(levels.has("cushion")).is_false()
	assert_bool(LateRun.levels(0).has("melanin")).is_false()


func test_a_player_who_only_watches_loses_every_dish_that_an_active_one_takes() -> void:
	for dish: int in DishDefs.DISH_COUNT:
		var idle: PackedFloat32Array = LateRun.average(dish, {}, BotPlayer.Style.PASSIVE, SEEDS)
		var active: PackedFloat32Array = LateRun.average(dish, {}, BotPlayer.Style.ACTIVE, SEEDS)
		var note: String = "dish %d: idle %s, active %s" % [dish + 1, idle, active]
		print("balance: ", note)
		assert_float(idle[LateRun.Score.TAKEN]).override_failure_message(note).is_less_equal(0.2)
		assert_float(active[LateRun.Score.TAKEN]).override_failure_message(note).is_greater_equal(
			0.8
		)
		# Watching the clock run out never pays more than taking the dish.
		assert_float(active[LateRun.Score.BIOMASS]).override_failure_message(note).is_greater(
			idle[LateRun.Score.BIOMASS]
		)
		# The dish has to be held for a while, and it is no race against the last second.
		var seconds: float = active[LateRun.Score.SECONDS]
		assert_float(seconds).override_failure_message(note).is_between(20.0, 38.0)
		var stand: float = seconds - active[LateRun.Score.STAND]
		assert_float(stand).override_failure_message(note).is_between(6.0, 20.0)


func test_each_side_of_every_fork_wins_somewhere() -> void:
	for def: MutationDef in MutationDefs.all():
		if not def.is_fork():
			continue
		if not HOME.has(def.id):
			assert_str(def.id).is_equal("hoarder")
			continue
		var mine: float = _score(def.id, HOME[def.id])[LateRun.Score.SECONDS]
		var other: float = _score(def.other_side, HOME[def.id])[LateRun.Score.SECONDS]
		var note: String = "%s %.2f, %s %.2f" % [def.id, mine, def.other_side, other]
		assert_float(mine).override_failure_message(note).is_less(other)


func test_the_sides_of_a_fork_play_differently() -> void:
	for side: String in TELLS:
		var other: String = MutationDefs.by_id(side).other_side
		var mine: PackedFloat32Array = _score(side, DishDefs.DISH_COLD)
		var theirs: PackedFloat32Array = _score(other, DishDefs.DISH_COLD)
		var tells: Dictionary = TELLS[side]
		for part: LateRun.Score in tells:
			var least: float = tells[part]
			var note: String = "%s %s: %.2f against %.2f" % [side, part, mine[part], theirs[part]]
			assert_float(mine[part]).override_failure_message(note).is_greater(theirs[part] * least)
	var hoarder: PackedFloat32Array = _score("hoarder", DishDefs.DISH_COLD)
	assert_float(hoarder[LateRun.Score.STORES]).is_greater(3.0)
	var parasite: PackedFloat32Array = _score("parasite", DishDefs.DISH_REACTOR)
	var fortress: PackedFloat32Array = _score("fortress", DishDefs.DISH_REACTOR)
	assert_float(fortress[LateRun.Score.LOST]).is_less(parasite[LateRun.Score.LOST] * 0.8)
