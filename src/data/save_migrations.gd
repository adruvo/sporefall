class_name SaveMigrations
extends RefCounted
## Save format versions and the chain that upgrades old files step by step.
##
## To change the format: bump CURRENT_VERSION, add _vN_to_vN+1, add it to migrate(),
## add test/fixtures/saves/vN+1.json and a test. Never edit an old step.
##
## v1: {version, biomass, total_biomass, runs, dish, mutations: {id: level},
##      dishes: {"0": {runs, best, consumed}}, records: {biomass, coverage, chain, kills},
##      hints: [], ending_seen}
## v2: every entry of dishes also has feats, the challenges done there as bits

const CURRENT_VERSION: int = 2


static func defaults() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"biomass": 0,
		"total_biomass": 0,
		"runs": 0,
		"dish": 0,
		"mutations": {},
		"dishes": {},
		"records": {"biomass": 0, "coverage": 0.0, "chain": 0, "kills": 0},
		"hints": [],
		"ending_seen": false,
	}


## Version stored in the data, 0 when missing or not a whole number.
static func version_of(data: Dictionary) -> int:
	var raw: Variant = data.get("version", 0)
	if raw is int:
		var whole: int = raw
		return whole
	if raw is float:
		var number: float = raw
		if number == floor(number):
			return int(number)
	return 0


static func can_migrate(data: Dictionary) -> bool:
	var version: int = version_of(data)
	return version >= 1 and version <= CURRENT_VERSION


## Returns upgraded data at CURRENT_VERSION, or an empty dictionary when the version is
## unknown (missing, zero, or newer than this build).
static func migrate(data: Dictionary) -> Dictionary:
	if not can_migrate(data):
		return {}
	var result: Dictionary = data.duplicate(true)
	if version_of(result) == 1:
		_v1_to_v2(result)
	result["version"] = CURRENT_VERSION
	return _fill_missing(result, defaults())


## Nobody has met a challenge before there were any.
static func _v1_to_v2(data: Dictionary) -> void:
	if not data.get("dishes") is Dictionary:
		return
	var dishes: Dictionary = data["dishes"]
	for key: Variant in dishes:
		if dishes[key] is Dictionary:
			var dish: Dictionary = dishes[key]
			dish["feats"] = 0


## Adds keys that exist in the template but not in the data. Keeps everything else.
static func _fill_missing(data: Dictionary, template: Dictionary) -> Dictionary:
	for key: Variant in template:
		if not data.has(key):
			data[key] = template[key]
		elif data[key] is Dictionary and template[key] is Dictionary:
			var child: Dictionary = data[key]
			var child_template: Dictionary = template[key]
			data[key] = _fill_missing(child, child_template)
	return data
