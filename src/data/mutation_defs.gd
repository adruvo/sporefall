class_name MutationDefs
extends RefCounted
## The mutation web: 64 nodes on six pages. The first page has five arms that each end in a
## fork, the later pages wake up with their dish.
## Rule nodes change how the colony behaves; the others scale a number per level.

const P: MutationDef.Unit = MutationDef.Unit.PERCENT
const C: MutationDef.Unit = MutationDef.Unit.COUNT
const S: MutationDef.Unit = MutationDef.Unit.SECONDS
const R: MutationDef.Unit = MutationDef.Unit.RULE
const G: MutationDef.Arm = MutationDef.Arm.GROWTH
const F: MutationDef.Arm = MutationDef.Arm.FEEDING
const O: MutationDef.Arm = MutationDef.Arm.SPORES
const W: MutationDef.Arm = MutationDef.Arm.WAR
const K: MutationDef.Arm = MutationDef.Arm.CONTROL

static var _all: Array[MutationDef] = []
static var _by_id: Dictionary[String, MutationDef] = {}
## Page the nodes that are being added belong to.
static var _page: int = 0


## The list stands before anybody asks for it: runs start on several threads.
static func _static_init() -> void:
	_build()


static func all() -> Array[MutationDef]:
	return _all


## The node with this id, null when there is none.
static func by_id(id: String) -> MutationDef:
	var found: MutationDef = _by_id.get(id)
	return found


static func _build() -> void:
	# id, arm, ring, offset, links, levels, cost, growth, unit, step
	_add("vigor", G, 1.0, 0.0, [], 3, 10, 1.9, P, 35.0)
	_add("pace", G, 2.0, -0.27, ["vigor"], 3, 18, 1.9, P, 12.0)
	_add("dense", G, 2.0, 0.27, ["vigor"], 3, 26, 2.0, P, 30.0)
	_add("tips", G, 3.0, -0.38, ["pace"], 3, 28, 1.9, C, 5.0)
	_add("fork", G, 3.0, -0.05, ["pace", "tips"], 1, 85, 1.0, R, 0.0)
	_add("mat", G, 3.0, 0.3, ["dense"], 1, 150, 1.0, R, 0.0)
	_add("appetite", F, 1.0, 0.0, [], 3, 12, 1.9, P, 30.0)
	_add("sense", F, 2.0, -0.27, ["appetite"], 1, 40, 1.0, R, 0.0)
	_add("sprout", F, 2.0, 0.27, ["appetite"], 2, 35, 2.2, C, 2.0)
	_add("combo", F, 3.0, -0.38, ["sense"], 2, 55, 2.2, P, 15.0)
	_add("chain", F, 3.0, -0.03, ["combo", "sprout"], 1, 140, 1.0, R, 0.0)
	_add("rich", F, 3.0, 0.33, ["sprout"], 2, 70, 2.4, C, 3.0)
	_add("burst", O, 1.0, 0.0, [], 3, 20, 2.0, C, 1.0)
	_add("range", O, 2.0, -0.27, ["burst"], 2, 30, 2.0, P, 30.0)
	_add("cooldown", O, 2.0, 0.27, ["burst"], 2, 40, 2.0, P, 30.0)
	_add("jump", O, 3.0, -0.3, ["range"], 1, 100, 1.0, R, 0.0)
	_add("twin", O, 3.0, 0.3, ["cooldown"], 1, 120, 1.0, R, 0.0)
	_add("enzymes", W, 1.0, 0.0, [], 3, 25, 1.9, P, 60.0)
	_add("bounty", W, 2.0, -0.27, ["enzymes"], 2, 45, 2.0, P, 50.0)
	_add("toxin", W, 2.0, 0.27, ["enzymes"], 1, 110, 1.0, R, 0.0)
	_add("symbiosis", W, 3.0, -0.3, ["bounty", "toxin"], 1, 180, 1.0, R, 0.0)
	_add("resist", W, 3.0, 0.3, ["toxin"], 1, 130, 1.0, R, 0.0)
	_add("energy", K, 1.0, 0.0, [], 3, 12, 1.8, C, 30.0)
	_add("pull", K, 2.0, -0.27, ["energy"], 2, 28, 2.0, P, 35.0)
	_add("regen", K, 2.0, 0.27, ["energy"], 2, 32, 2.0, P, 50.0)
	_add("cut", K, 3.0, -0.3, ["pull"], 2, 38, 2.0, P, 50.0)
	_add("time", K, 3.0, 0.3, ["regen"], 2, 90, 2.4, S, 5.0)
	_fork("runner", "cushion", G, ["fork", "mat"], 62)
	_fork("hoarder", "glutton", F, ["chain", "rich"], 58)
	_fork("mortar", "cloud", O, ["jump", "twin"], 56)
	_fork("parasite", "fortress", W, ["symbiosis", "resist"], 64)
	_fork("shepherd", "reaper", K, ["cut", "time"], 60)
	_build_uv()
	_build_late()


## The pages of the later dishes: offset is the angle on the page, from the top.
static func _build_uv() -> void:
	_page = DishDefs.DISH_UV
	_add("melanin", W, 1.0, 0.0, [], 2, 440, 2.0, P, 30.0)
	_add("dark", G, 1.0, 2.1, [], 1, 520, 1.0, R, 0.0)
	_add("noon", F, 1.0, 4.2, [], 2, 260, 2.0, S, 2.0)
	_add("photo", G, 2.0, -0.35, ["melanin"], 1, 600, 1.0, R, 0.0)
	_add("ash", O, 2.0, 0.55, ["melanin"], 1, 560, 1.0, R, 0.0)
	_add("umbra", W, 2.0, 1.75, ["dark"], 2, 340, 2.0, P, 40.0)
	_add("lens", K, 2.0, 2.65, ["dark"], 2, 480, 2.0, P, 15.0)
	_add("nectar", F, 2.0, 3.85, ["noon"], 2, 320, 2.0, P, 60.0)
	_add("capacitor", K, 2.0, 4.75, ["noon"], 1, 640, 1.0, R, 0.0)


static func _build_late() -> void:
	_page = DishDefs.DISH_COLD
	_add("antifreeze", G, 1.0, 0.0, [], 3, 1200, 1.8, P, 22.0)
	_add("ember", F, 1.0, 2.1, [], 2, 1350, 2.0, P, 18.0)
	_add("icebreaker", O, 1.0, 4.2, [], 2, 1050, 2.0, P, 50.0)
	_add("furnace", K, 2.0, 1.05, ["antifreeze", "ember"], 1, 2450, 1.0, R, 0.0)
	_add("oldwood", W, 2.0, 5.2, ["antifreeze", "icebreaker"], 1, 2300, 1.0, R, 0.0)
	_page = DishDefs.DISH_REACTOR
	_add("anchor", G, 1.0, 0.0, [], 2, 2100, 1.9, P, 35.0)
	_add("mucus", W, 1.0, 2.1, [], 3, 1950, 1.8, P, 25.0)
	_add("sticky", F, 1.0, 4.2, [], 1, 3650, 1.0, R, 0.0)
	_add("slipstream", K, 2.0, 5.2, ["anchor", "sticky"], 2, 2450, 1.9, P, 50.0)
	_add("barbs", O, 2.0, 1.05, ["anchor", "mucus"], 1, 4100, 1.0, R, 0.0)
	_page = DishDefs.DISH_BLOOD
	_add("septa", G, 1.0, 0.0, [], 2, 1950, 1.9, P, 40.0)
	_add("scab", K, 1.0, 2.1, [], 2, 1700, 1.9, S, 2.0)
	_add("memory", W, 1.0, 4.2, [], 1, 3900, 1.0, R, 0.0)
	_add("apoptosis", F, 2.0, 5.2, ["septa", "memory"], 1, 3400, 1.0, R, 0.0)
	_add("fever", G, 2.0, 1.05, ["septa", "scab"], 1, 4100, 1.0, R, 0.0)
	_page = DishDefs.DISH_LAB
	_add("corrosion", W, 1.0, 0.0, [], 2, 2650, 1.9, P, 50.0)
	_add("adrenaline", K, 1.0, 2.1, [], 2, 2950, 1.9, S, 4.0)
	_add("legion", O, 1.0, 4.2, [], 1, 5300, 1.0, R, 0.0)


## Two nodes at the end of an arm that exclude each other.
static func _fork(
	left: String, right: String, arm: MutationDef.Arm, links: Array[String], cost: int
) -> void:
	_add(left, arm, 4.0, -0.2, links, 1, cost, 1.0, R, 0.0).other_side = right
	_add(right, arm, 4.0, 0.2, links, 1, cost, 1.0, R, 0.0).other_side = left


static func _add(
	id: String,
	arm: MutationDef.Arm,
	ring: float,
	offset: float,
	links: Array[String],
	max_level: int,
	cost: int,
	growth: float,
	unit: MutationDef.Unit,
	step: float
) -> MutationDef:
	var def: MutationDef = MutationDef.new()
	def.id = id
	def.arm = arm
	def.ring = ring
	def.offset = offset
	def.links = PackedStringArray(links)
	def.max_level = max_level
	def.cost = cost
	def.growth = growth
	def.unit = unit
	def.step = step
	def.dish_required = _page
	_all.append(def)
	_by_id[id] = def
	return def
