class_name DishGrid
extends RefCounted
## Cell storage of one round dish. One byte of kind per cell plus two RGBA byte buffers
## that the view uploads to textures unchanged, so nothing is converted per frame.
##
## tex_a: R mycelium, G rival, B antibiotic, A always 255.
## tex_b: R depth along the hypha (half steps, clamped), G birth time (6 tick units),
##        B symbiont flag, A always 255.

const SIZE: int = 192
const CELLS: int = SIZE * SIZE
const CENTER: float = 96.0
const RADIUS: float = 91.0
const BIRTH_TICKS: int = 6

const EMPTY: int = 0
const MYCELIUM: int = 1
const RIVAL: int = 2
const ANTIBIOTIC: int = 3
const WALL: int = 4

## The eight neighbors as index offsets. The wall ring keeps every lookup in range.
const NEIGHBORS: PackedInt32Array = [-1, 1, -SIZE, SIZE, -SIZE - 1, -SIZE + 1, SIZE - 1, SIZE + 1]

var kind: PackedByteArray = PackedByteArray()
var colony: PackedByteArray = PackedByteArray()
var node_at: PackedByteArray = PackedByteArray()
var depth: PackedInt32Array = PackedInt32Array()
var tex_a: PackedByteArray = PackedByteArray()
var tex_b: PackedByteArray = PackedByteArray()

var dish_cells: int = 0
var mycelium_cells: int = 0
var rival_cells: int = 0
## Set whenever a cell changes, the view clears it after uploading the textures.
var dirty: bool = true


func _init() -> void:
	kind.resize(CELLS)
	colony.resize(CELLS)
	node_at.resize(CELLS)
	depth.resize(CELLS)
	tex_a.resize(CELLS * 4)
	tex_b.resize(CELLS * 4)
	for y: int in SIZE:
		for x: int in SIZE:
			var index: int = y * SIZE + x
			var dx: float = float(x) + 0.5 - CENTER
			var dy: float = float(y) + 0.5 - CENTER
			var inside: bool = dx * dx + dy * dy <= RADIUS * RADIUS
			kind[index] = EMPTY if inside else WALL
			tex_a[index * 4 + 3] = 255
			tex_b[index * 4 + 3] = 255
			if inside:
				dish_cells += 1


static func index_of(x: float, y: float) -> int:
	return clampi(int(y), 0, SIZE - 1) * SIZE + clampi(int(x), 0, SIZE - 1)


static func cell_center(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(float(index % SIZE) + 0.5, float(index / SIZE) + 0.5)


static func inside_dish(x: float, y: float) -> bool:
	var dx: float = x - CENTER
	var dy: float = y - CENTER
	return dx * dx + dy * dy <= (RADIUS - 0.5) * (RADIUS - 0.5)


## Share of the dish covered by mycelium, 0 to 1.
func coverage() -> float:
	return float(mycelium_cells) / float(maxi(dish_cells, 1))


func set_mycelium(index: int, cell_depth: int, tick: int, symbiont: bool = false) -> void:
	var old: int = kind[index]
	if old == WALL or old == MYCELIUM:
		return
	if old == RIVAL:
		rival_cells -= 1
	kind[index] = MYCELIUM
	colony[index] = 0
	depth[index] = cell_depth
	mycelium_cells += 1
	var at: int = index * 4
	tex_a[at] = 255
	tex_a[at + 1] = 0
	tex_a[at + 2] = 0
	tex_b[at] = mini(cell_depth >> 1, 255)
	@warning_ignore("integer_division")
	tex_b[at + 1] = mini(tick / BIRTH_TICKS, 255)
	tex_b[at + 2] = 255 if symbiont else 0
	dirty = true


func set_rival(index: int, colony_id: int) -> void:
	var old: int = kind[index]
	if old == WALL or old == RIVAL:
		return
	if old == MYCELIUM:
		mycelium_cells -= 1
	kind[index] = RIVAL
	colony[index] = colony_id
	rival_cells += 1
	var at: int = index * 4
	tex_a[at] = 0
	tex_a[at + 1] = 255
	tex_a[at + 2] = 0
	dirty = true


func set_antibiotic(index: int) -> void:
	if kind[index] != EMPTY:
		return
	kind[index] = ANTIBIOTIC
	tex_a[index * 4 + 2] = 255
	dirty = true


## Back to bare agar. Walls stay walls.
func clear(index: int) -> void:
	var old: int = kind[index]
	if old == WALL or old == EMPTY:
		return
	if old == MYCELIUM:
		mycelium_cells -= 1
	elif old == RIVAL:
		rival_cells -= 1
	kind[index] = EMPTY
	colony[index] = 0
	var at: int = index * 4
	tex_a[at] = 0
	tex_a[at + 1] = 0
	tex_a[at + 2] = 0
	tex_b[at + 2] = 0
	dirty = true


## Indexes of all dish cells within radius of a point.
func cells_in_circle(cx: float, cy: float, radius: float) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var from_y: int = maxi(int(cy - radius), 0)
	var to_y: int = mini(int(cy + radius) + 1, SIZE - 1)
	var from_x: int = maxi(int(cx - radius), 0)
	var to_x: int = mini(int(cx + radius) + 1, SIZE - 1)
	var limit: float = radius * radius
	for y: int in range(from_y, to_y + 1):
		var dy: float = float(y) + 0.5 - cy
		for x: int in range(from_x, to_x + 1):
			var dx: float = float(x) + 0.5 - cx
			if dx * dx + dy * dy <= limit and kind[y * SIZE + x] != WALL:
				result.append(y * SIZE + x)
	return result


func count_kind_in_circle(cx: float, cy: float, radius: float, wanted: int) -> int:
	var count: int = 0
	for index: int in cells_in_circle(cx, cy, radius):
		if kind[index] == wanted:
			count += 1
	return count
