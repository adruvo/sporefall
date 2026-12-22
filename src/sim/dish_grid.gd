class_name DishGrid
extends RefCounted
## Cell storage of one round dish. One byte of kind per cell plus two RGBA byte buffers
## that the view uploads to textures unchanged, so nothing is converted per frame.
##
## tex_a: R mycelium, G rival, B antibiotic or ice, A scar of an
## eaten nutrient or the scab of a cut.
## tex_b: R distance to the origin along the colony (about one step per cell),
##        G birth time (6 tick units), B symbiont or sick flag, A vein strength.
## Every channel of tex_b is zero on a cell without mycelium, so the shader can divide a
## blurred channel by the blurred mycelium and never sees a seam at the edge.
##
## Each mycelium cell knows the cell it hangs on and how much of the colony hangs on it
## (flow). New growth feeds flow back over a short stretch at once; VeinTree works out the
## whole colony a little later and corrects it through lay_vein.

const SIZE: int = 192
const CELLS: int = SIZE * SIZE
const CENTER: float = 96.0
const RADIUS: float = 91.0
const BIRTH_TICKS: int = 6
## Length of a straight and of a diagonal step. Their ratio keeps paths close to straight
## lines in every direction.
const STEP: int = 5
const DIAGONAL_STEP: int = 7
const DEPTH_PER_LEVEL: int = 8
## How much rough ground adds to a step. Growth follows the valleys, so many small paths
## meet in few and the veins branch like a river instead of running side by side.
const MAX_ROUGHNESS: int = 9
## Every this many new cells one of them sends its flow back toward the origin.
const FLOW_EVERY: int = 4
const MAX_FLOW: int = 4000
const MAX_WALK: int = 24

const EMPTY: int = 0
const MYCELIUM: int = 1
const RIVAL: int = 2
const ANTIBIOTIC: int = 3
const WALL: int = 4
## Hard ground of the later dishes: ice of the cold room and the scab of a cut.
const ICE: int = 5
const SCAB: int = 6

## The eight neighbors as index offsets. The wall ring keeps every lookup in range.
const NEIGHBORS: PackedInt32Array = [-1, 1, -SIZE, SIZE, -SIZE - 1, -SIZE + 1, SIZE - 1, SIZE + 1]

static var _vein_levels: PackedByteArray = PackedByteArray()
static var _roughness: PackedByteArray = PackedByteArray()

var kind: PackedByteArray = PackedByteArray()
var colony: PackedByteArray = PackedByteArray()
var node_at: PackedByteArray = PackedByteArray()
var depth: PackedInt32Array = PackedInt32Array()
## The cell this one grew from, -1 for a spore or a cell without mycelium.
var parent: PackedInt32Array = PackedInt32Array()
## Tick of growth and a serial number. A parent with a higher serial is a regrown cell.
var grown_tick: PackedInt32Array = PackedInt32Array()
var serial: PackedInt32Array = PackedInt32Array()
var flow: PackedInt32Array = PackedInt32Array()
var tex_a: PackedByteArray = PackedByteArray()
var tex_b: PackedByteArray = PackedByteArray()

var dish_cells: int = 0
var mycelium_cells: int = 0
var rival_cells: int = 0
## Tick of the run, for growth whose age matters.
var now: int = 0
## Set whenever a cell changes, the view clears it after uploading the textures.
var dirty: bool = true

## Off in a dish with a virus: the channel of the symbionts shows the sick cells there.
var show_symbionts: bool = true

var _next_serial: int = 1


func _init() -> void:
	kind.resize(CELLS)
	colony.resize(CELLS)
	node_at.resize(CELLS)
	depth.resize(CELLS)
	parent.resize(CELLS)
	parent.fill(-1)
	grown_tick.resize(CELLS)
	serial.resize(CELLS)
	flow.resize(CELLS)
	tex_a.resize(CELLS * 4)
	tex_b.resize(CELLS * 4)
	for y: int in SIZE:
		for x: int in SIZE:
			var index: int = y * SIZE + x
			var dx: float = float(x) + 0.5 - CENTER
			var dy: float = float(y) + 0.5 - CENTER
			var inside: bool = dx * dx + dy * dy <= RADIUS * RADIUS
			kind[index] = EMPTY if inside else WALL
			if inside:
				dish_cells += 1
	if _vein_levels.is_empty():
		_vein_levels = _build_vein_levels()
		_roughness = _build_roughness()


static func index_of(x: float, y: float) -> int:
	return clampi(int(y), 0, SIZE - 1) * SIZE + clampi(int(x), 0, SIZE - 1)


static func cell_center(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(float(index % SIZE) + 0.5, float(index / SIZE) + 0.5)


static func inside_dish(x: float, y: float) -> bool:
	var dx: float = x - CENTER
	var dy: float = y - CENTER
	return dx * dx + dy * dy <= (RADIUS - 0.5) * (RADIUS - 0.5)


## Cells along a straight line, in order, each once in a row.
static func cells_on_line(from: Vector2, to: Vector2) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var samples: int = maxi(ceili(from.distance_to(to) * 1.5), 1)
	for sample: int in samples + 1:
		var at: Vector2 = from.lerp(to, float(sample) / float(samples))
		var cell: int = index_of(at.x, at.y)
		if result.is_empty() or result[result.size() - 1] != cell:
			result.append(cell)
	return result


## Share of the dish covered by mycelium, 0 to 1.
func coverage() -> float:
	return float(mycelium_cells) / float(maxi(dish_cells, 1))


## from is the cell it grew out of, -1 when it starts a new colony at root_depth. The cell
## then hangs on whichever neighbor is closest to the origin, which keeps veins straight.
func set_mycelium(
	index: int, root_depth: int, tick: int, symbiont: bool = false, from: int = -1
) -> void:
	var old: int = kind[index]
	if old == WALL or old == MYCELIUM:
		return
	if old == RIVAL:
		rival_cells -= 1
	kind[index] = MYCELIUM
	colony[index] = 0
	var up: int = _closest_to_origin(index) if from >= 0 else -1
	if up < 0:
		up = from
		depth[index] = root_depth if from < 0 else depth[from] + STEP
	mycelium_cells += 1
	var at: int = index * 4
	tex_a[at] = 255
	tex_a[at + 1] = 0
	tex_a[at + 2] = 0
	@warning_ignore("integer_division")
	tex_b[at] = mini(depth[index] / DEPTH_PER_LEVEL, 255)
	@warning_ignore("integer_division")
	tex_b[at + 1] = mini(tick / BIRTH_TICKS, 255)
	tex_b[at + 2] = 255 if symbiont and show_symbionts else 0
	tex_b[at + 3] = 0
	parent[index] = up
	grown_tick[index] = tick
	serial[index] = _next_serial
	flow[index] = 0
	if _next_serial % FLOW_EVERY == 0:
		_feed_back(index)
	_next_serial += 1
	dirty = true


## Age of a mycelium cell in ticks, 0 for anything else.
func age_of(index: int, tick: int) -> int:
	return tick - grown_tick[index] if kind[index] == MYCELIUM else 0


## Marks the crater an eaten nutrient leaves: a strong rim and a weaker middle.
func add_scar(cx: float, cy: float, radius: float) -> void:
	for index: int in cells_in_circle(cx, cy, radius + 1.2):
		var share: float = cell_center(index).distance_to(Vector2(cx, cy)) / (radius + 1.2)
		tex_a[index * 4 + 3] = int(lerpf(90.0, 255.0, share * share))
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
	_forget(index)
	dirty = true


func set_antibiotic(index: int) -> void:
	if kind[index] != EMPTY:
		return
	kind[index] = ANTIBIOTIC
	tex_a[index * 4 + 2] = 255
	dirty = true


func set_ice(index: int) -> void:
	if _set_hard(index, ICE):
		tex_a[index * 4 + 2] = 255


func set_scab(index: int) -> void:
	if _set_hard(index, SCAB):
		tex_a[index * 4 + 3] = 255


## Marks a cell of the colony as sick. Shares the channel of the symbionts.
func set_sick(index: int, on: bool) -> void:
	if kind[index] == MYCELIUM:
		tex_b[index * 4 + 2] = 255 if on else 0
		dirty = true


## Hard ground takes the place of bare agar or of the colony.
func _set_hard(index: int, hard: int) -> bool:
	var old: int = kind[index]
	if old != EMPTY and old != MYCELIUM:
		return false
	if old == MYCELIUM:
		mycelium_cells -= 1
		_forget(index)
	kind[index] = hard
	tex_a[index * 4] = 0
	dirty = true
	return true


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
	if old == SCAB:
		tex_a[at + 3] = 0
	_forget(index)
	dirty = true


## The mycelium neighbor with the shortest way to the origin, -1 without one. Also sets
## the depth of the new cell.
func _closest_to_origin(index: int) -> int:
	var best: int = -1
	var best_depth: int = 1 << 30
	var rough: int = _roughness[index]
	for side: int in 8:
		var next: int = index + NEIGHBORS[side]
		if kind[next] != MYCELIUM:
			continue
		var reach: int = depth[next] + rough + (STEP if side < 4 else DIAGONAL_STEP)
		if reach < best_depth:
			best_depth = reach
			best = next
	if best >= 0:
		depth[index] = best_depth
	return best


func _forget(index: int) -> void:
	tex_b.encode_u32(index * 4, 0)
	parent[index] = -1
	flow[index] = 0


## Adds flow to the cells between a new cell and its origin, MAX_WALK at most. Serials fall
## along the chain, so a regrown cell ends the walk and no loop is possible.
func _feed_back(index: int) -> void:
	var at: int = index
	var walked: int = 0
	while walked < MAX_WALK:
		walked += 1
		var carried: int = flow[at] + FLOW_EVERY
		if carried <= MAX_FLOW:
			flow[at] = carried
			tex_b[at * 4 + 3] = _vein_levels[carried]
		var up: int = parent[at]
		if up < 0 or serial[up] >= serial[at] or kind[up] != MYCELIUM:
			return
		at = up


## Vein strength by flow: logarithmic, so twigs show early and trunks keep growing.
static func _build_vein_levels() -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(MAX_FLOW + 1)
	for carried: int in MAX_FLOW + 1:
		levels[carried] = int(255.0 * log(1.0 + float(carried)) / log(1.0 + float(MAX_FLOW)))
	return levels


## Ground that is hard or easy to cross. The same in every dish, it only shapes veins.
static func _build_roughness() -> PackedByteArray:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.11
	noise.fractal_octaves = 2
	noise.seed = 5
	var ground: PackedByteArray = PackedByteArray()
	ground.resize(CELLS)
	for index: int in CELLS:
		var at: Vector2 = cell_center(index)
		var height: float = clampf(noise.get_noise_2d(at.x, at.y) * 1.3 + 0.5, 0.0, 1.0)
		ground[index] = int(height * float(MAX_ROUGHNESS))
	return ground


## Cost of entering a cell from one of its eight sides.
func step_cost(index: int, side: int) -> int:
	return _roughness[index] + (STEP if side < 4 else DIAGONAL_STEP)


## Hangs a mycelium cell on a freshly worked out vein tree.
func lay_vein(index: int, from: int, reach: int, carried: int) -> void:
	parent[index] = from
	depth[index] = reach
	flow[index] = mini(carried, MAX_FLOW)
	@warning_ignore("integer_division")
	tex_b[index * 4] = mini(reach / DEPTH_PER_LEVEL, 255)
	@warning_ignore("integer_division")
	tex_b[index * 4 + 3] = _vein_levels[mini(carried, MAX_FLOW)]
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
