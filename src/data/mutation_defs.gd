class_name MutationDefs
extends RefCounted
## The mutation web of the slice: 36 nodes on five arms, nine of them awake only from the
## second dish on. 1.0 is planned at about 70.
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


static func all() -> Array[MutationDef]:
	if _all.is_empty():
		_build()
	return _all


## The node with this id, null when there is none.
static func by_id(id: String) -> MutationDef:
	if _all.is_empty():
		_build()
	var found: MutationDef = _by_id.get(id)
	return found


static func _build() -> void:
	# id, arm, ring, offset, links, levels, cost, growth, unit, step
	_add("vigor", G, 1.0, 0.0, [], 3, 10, 1.9, P, 25.0)
	_add("pace", G, 2.0, -0.27, ["vigor"], 3, 18, 1.9, P, 12.0)
	_add("dense", G, 2.0, 0.27, ["vigor"], 3, 22, 2.0, P, 30.0)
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
	_add("dark", G, 3.85, -0.05, ["fork"], 1, 520, 1.0, R, 0.0).dish_required = 1
	_add("melanin", W, 3.85, 0.3, ["resist"], 2, 440, 2.0, P, 30.0).dish_required = 1
	_add("photo", G, 3.85, 0.3, ["mat"], 1, 600, 1.0, R, 0.0).dish_required = 1
	_add("nectar", F, 3.85, -0.2, ["combo", "chain"], 2, 320, 2.0, P, 60.0).dish_required = 1
	_add("noon", F, 3.85, 0.15, ["chain", "rich"], 2, 260, 2.0, S, 2.0).dish_required = 1
	_add("ash", O, 3.85, 0.3, ["twin"], 1, 560, 1.0, R, 0.0).dish_required = 1
	_add("umbra", W, 3.85, -0.3, ["symbiosis"], 2, 340, 2.0, P, 40.0).dish_required = 1
	_add("capacitor", K, 3.85, -0.3, ["cut"], 1, 640, 1.0, R, 0.0).dish_required = 1
	_add("lens", K, 3.85, 0.3, ["time"], 2, 480, 2.0, P, 15.0).dish_required = 1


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
	_all.append(def)
	_by_id[id] = def
	return def
