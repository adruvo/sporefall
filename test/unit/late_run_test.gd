extends GdUnitTestSuite
## The end of every dish: a colony with everything it can grow, on the hardest tier. Leading
## it has to matter, and no side of a fork may be the right answer everywhere.

const SEEDS: int = 5
const FORK_SEEDS: int = 16
## A dish in which each side takes the dish sooner than the other one.
## Measured with tools/late_probe.gd -- --forks. The hoarder is there for the biomass.
const HOME: Dictionary[String, int] = {
	"runner": DishDefs.DISH_COLD,
	"cushion": DishDefs.DISH_LAB,
	"glutton": DishDefs.DISH_LAB,
	"mortar": DishDefs.DISH_LAB,
	"cloud": DishDefs.DISH_COLD,
	"parasite": DishDefs.DISH_UV,
	"fortress": DishDefs.DISH_LAB,
	"shepherd": DishDefs.DISH_UV,
	"reaper": DishDefs.DISH_LAB,
}

var _known: Dictionary[String, Vector4] = {}


func _score(side: String, dish: int) -> Vector4:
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
		var idle: Vector4 = LateRun.average(dish, {}, BotPlayer.Style.PASSIVE, SEEDS)
		var active: Vector4 = LateRun.average(dish, {}, BotPlayer.Style.ACTIVE, SEEDS)
		var note: String = "dish %d: idle %s, active %s" % [dish + 1, idle, active]
		print("balance: ", note)
		assert_float(idle.x).override_failure_message(note).is_less_equal(0.2)
		assert_float(active.x).override_failure_message(note).is_greater_equal(0.8)
		# Watching the clock run out never pays more than taking the dish.
		assert_float(active.w).override_failure_message(note).is_greater(idle.w)
		# Not over in a blink, and never a race against the last second either.
		assert_float(active.y).override_failure_message(note).is_between(12.0, 35.0)


func test_each_side_of_every_fork_wins_somewhere() -> void:
	for def: MutationDef in MutationDefs.all():
		if not def.is_fork():
			continue
		if not HOME.has(def.id):
			assert_str(def.id).is_equal("hoarder")
			continue
		var mine: Vector4 = _score(def.id, HOME[def.id])
		var other: Vector4 = _score(def.other_side, HOME[def.id])
		var note: String = "%s %s, %s %s" % [def.id, mine, def.other_side, other]
		assert_float(mine.y).override_failure_message(note).is_less(other.y)
	var hoarder: Vector4 = _score("hoarder", DishDefs.DISH_LAB)
	assert_float(hoarder.w).is_greater(_score("glutton", DishDefs.DISH_LAB).w * 1.2)
