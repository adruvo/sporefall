class_name SimEvents
extends RefCounted
## Things that happened during the last ticks, for the view to turn into pops, numbers and
## sounds. The sim never waits for the view: it appends, the view reads and clears.

enum Kind {
	DROP,
	NUTRIENT,
	COLONY_DEAD,
	BURST,
	SPORE_LAND,
	FIZZ,
	PRUNE,
	ZAP,
	JUMP,
	BURN,
	CONSUMED,
	BITE,
	TIME_UP,
	## Sap freed by a cut reached the edge: from the cut to the new tip.
	SHOOT,
	## A cut that started a surge. value is the sap it freed.
	SURGE,
	BLOOM,
	FLASH_MARK,
	FLASH,
	ESCAPE,
	## Cold room: a crystal starts at the rim, ice breaks (value cells, x2 radius).
	ICE_SEED,
	ICE_BREAK,
	## Bioreactor: the pump turns, food and swimmers come in, a swimmer eats or dies.
	PUMP,
	FEED,
	SWIMMER_IN,
	GRAZE,
	SWIMMER_DEAD,
	## Blood agar: the needle marks a spot, the virus is in, sick growth dies, a sick patch
	## was burst in time.
	NEEDLE,
	OUTBREAK,
	ROT,
	CURED,
	## The lab: a machine lost its power. x2 is the machine.
	LINE_CUT,
	## A heavy spore came down.
	MORTAR,
	## The lab drops a resistant strain: marked, landed, or caught in the air by a burst.
	STRAIN_MARK,
	STRAIN_LAND,
	CAUGHT,
	## A stroke cut a rival to pieces. value is the number of cells that died.
	SEVER,
	## The lab: a machine announces itself, starts or ends its shift. value is the machine, x2
	## the LabShifts.Change.
	SHIFT,
	## The dish is nearly taken and fights back. value is how many seconds it takes to hold it.
	STAND,
	## A burst opened stores of food. value is what they paid.
	STORE,
	## A blow of the last stand: announced, landed, or answered in time (value biomass). x2 is
	## the radius.
	STAND_MARK,
	STAND_BLOW,
	STAND_PARRY,
	## Whole waves were answered: the dish gets angrier. value is the step of fury.
	STAND_FURY,
}

const STRIDE: int = 5
const MAX_EVENTS: int = 256

var count: int = 0

var _kinds: PackedInt32Array = PackedInt32Array()
var _data: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	_kinds.resize(MAX_EVENTS)
	_data.resize(MAX_EVENTS * STRIDE)


## position is in grid cells. value and second depend on the kind (gain, chain, target).
func add(
	kind: Kind, x: float, y: float, value: float = 0.0, x2: float = 0.0, y2: float = 0.0
) -> void:
	if count >= MAX_EVENTS:
		return
	_kinds[count] = kind
	var at: int = count * STRIDE
	_data[at] = x
	_data[at + 1] = y
	_data[at + 2] = value
	_data[at + 3] = x2
	_data[at + 4] = y2
	count += 1


func clear() -> void:
	count = 0


func kind_at(index: int) -> Kind:
	return _kinds[index] as Kind


func position_at(index: int) -> Vector2:
	return Vector2(_data[index * STRIDE], _data[index * STRIDE + 1])


func value_at(index: int) -> float:
	return _data[index * STRIDE + 2]


func second_at(index: int) -> Vector2:
	return Vector2(_data[index * STRIDE + 3], _data[index * STRIDE + 4])


## How many events of one kind are waiting. Used by tests and the bot.
func count_of(kind: Kind) -> int:
	var total: int = 0
	for index: int in count:
		if _kinds[index] == kind:
			total += 1
	return total
