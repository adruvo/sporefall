class_name DishView
extends Control
## Shows one DishSim: uploads the grid buffers to two textures, lets the dish shader make
## them organic, and hosts the overlay with nodes, tips, spores and effects. Reads the
## sim, never changes it.

const SHADER: Shader = preload("res://src/game/dish.gdshader")
## The shader quad is this much larger than the grid (room for the rim shadow).
const QUAD_SCALE: float = 1.06
## Slow enough to be a current. A surge doubles it at most, the end of a dish more.
const PULSE_SPEED: float = 1.9
const MAX_SHADOWS: int = 4
const MAX_COILS: int = 3
const MAX_RIPPLES: int = 4
const RIPPLE_SECONDS: float = 0.7
## How far the ring of the strongest blow gets, in dish radii.
const RIPPLE_REACH: float = 1.1
## Coverage from which finished growth steps back, and at which it has done so.
const SETTLE_FROM: float = 0.35
const SETTLE_AT: float = 0.8
## More ticks than this between two frames are no play.
const SKIPPED_TICKS: int = 25
## How fast the drawn current turns for one cell per tick of the real one.
const SWIRL_SPEED: float = 1.3

var sim: DishSim:
	set = set_sim
var shake_offset: Vector2 = Vector2.ZERO
## 0 to 1, the wave of light when the dish is consumed.
var takeover: float = 0.0
var dimmed: float = 0.0
## 0 to 1, the glass of the last dish breaks.
var crack: float = 0.0
## Ticks of growth after the run ended, so the overgrowth ages like the rest.
var ticks_after: int = 0
var overlay: DishOverlay
## True in the frames in which the things on the dish have moved: the run has ticked, the
## picture shakes, or time passes without a run. The layers draw themselves only then.
var fresh: bool = true

var _surface: ColorRect
var _material: ShaderMaterial
var _image_a: Image
var _image_b: Image
var _texture_a: ImageTexture
var _texture_b: ImageTexture
var _time: float = 0.0
var _pulse: float = 0.0
var _surge: float = 0.0
var _awake: float = 1.0
## Centre and power (z) of the last blows, and their age in seconds.
var _ripples: PackedVector3Array = PackedVector3Array()
var _ripple_age: PackedFloat32Array = PackedFloat32Array()
var _next_ripple: int = 0
var _swirl: float = 0.0
## A machine of the lab fades in and out with its shift.
var _lamp: float = 0.0
var _cold: float = 0.0
var _stand: float = 0.0
var _settle: float = 0.0
var _ordered_tick: int = 0
var _pools: ThreatPools = ThreatPools.new()
var _drawn_tick: int = -1
var _drawn_shake: Vector2 = Vector2.ZERO
var _since: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = ShaderVariant.current(SHADER)
	_material.set_shader_parameter("noise_tex", Grain.pattern(0.02, 3))
	_material.set_shader_parameter("fiber_tex", Grain.pattern(0.09, 2))
	_surface = ColorRect.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.material = _material
	add_child(_surface)
	var chamber: ChamberLayer = ChamberLayer.new()
	chamber.view = self
	chamber.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(chamber)
	var hazards: HazardLayer = HazardLayer.new()
	hazards.view = self
	hazards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hazards)
	var strains: StrainLayer = StrainLayer.new()
	strains.view = self
	strains.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(strains)
	var stand: StandLayer = StandLayer.new()
	stand.view = self
	stand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stand)
	var rim: RimLayer = RimLayer.new()
	rim.view = self
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rim)
	overlay = DishOverlay.new()
	overlay.view = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	_apply_colors()
	Events.setting_changed.connect(_on_setting_changed)
	resized.connect(_layout)
	_layout()
	if sim != null:
		_apply_dish()
		_upload(true)


func set_sim(value: DishSim) -> void:
	sim = value
	takeover = 0.0
	crack = 0.0
	ticks_after = 0
	_surge = 0.0
	_settle = 0.0
	_ordered_tick = 0
	_pools.reset()
	_ripple_age.fill(RIPPLE_SECONDS)
	if overlay != null:
		overlay.reset()
	if is_node_ready() and sim != null:
		_apply_dish()
		_upload(true)


func _process(delta: float) -> void:
	_time += delta
	if sim == null:
		return
	_since += delta
	var ticked: bool = sim.ticks != _drawn_tick or _since >= 1.0 / 29.0
	fresh = ticked or shake_offset != _drawn_shake
	if fresh:
		_since = 0.0
		_drawn_tick = sim.ticks
		_drawn_shake = shake_offset
	_upload(false)
	_surface.position = _quad_rect().position + shake_offset
	var surging: bool = sim.pruner.is_surging() or sim.tempo.is_quick(sim.ticks)
	surging = surging and sim.phase == DishSim.Phase.RUNNING
	# The light of the whole mat turns up and down slowly, never at a stroke.
	_surge = move_toward(_surge, 1.0 if surging else 0.0, delta * (0.8 if surging else 0.45))
	if not Juice.reduced_motion:
		_pulse = fmod(_pulse + delta * PULSE_SPEED * (1.0 + 0.6 * _surge + 1.6 * takeover), TAU)
	_material.set_shader_parameter("time", _time)
	_material.set_shader_parameter("pulse_phase", _pulse)
	_material.set_shader_parameter("surge", _surge)
	# A mat that a missed shot has tired looks as dull as one that dozes.
	var asleep: bool = sim.drive.is_held_back or sim.tempo.is_tired(sim.ticks)
	asleep = asleep and sim.phase == DishSim.Phase.RUNNING
	_awake = move_toward(_awake, 0.0 if asleep else 1.0, delta * (0.6 if asleep else 1.2))
	_material.set_shader_parameter("awake", _awake)
	@warning_ignore("integer_division")
	var birth: float = float((sim.ticks + ticks_after) / DishGrid.BIRTH_TICKS) / 255.0
	_material.set_shader_parameter("birth_now", birth)
	_material.set_shader_parameter("lamp_angle", sim.chamber.angle)
	_material.set_shader_parameter("takeover", takeover)
	_material.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	_material.set_shader_parameter("dim", dimmed)
	_material.set_shader_parameter("crack", crack)
	_update_hazards(delta)
	_update_ripples(delta)
	_update_order(delta)


## 0 to 1, how far the finished growth has stepped back.
func settled() -> float:
	return _settle


## The order of the eye on a full dish: the threat, the open edge, the heart of the colony, and
## last the growth that is done.
func _update_order(delta: float) -> void:
	# A picture of a later moment (gallery, bench) is not faded into.
	if sim.ticks - _ordered_tick > SKIPPED_TICKS:
		delta = 10.0
	_ordered_tick = sim.ticks
	var running: bool = sim.phase == DishSim.Phase.RUNNING
	var share: float = smoothstep(SETTLE_FROM, SETTLE_AT, sim.grid.coverage())
	_settle = move_toward(_settle, share if running else _settle, delta * 0.8)
	_material.set_shader_parameter("settle", _settle)
	var pools: PackedVector4Array = _pools.update(sim, delta)
	_material.set_shader_parameter("pool_count", pools.size())
	if not pools.is_empty():
		pools.resize(ThreatPools.MOST)
		_material.set_shader_parameter("pools", pools)


## Something hit the colony here. power is 0 to 1. A weak blow does not push out a strong one.
func ripple(grid_point: Vector2, power: float) -> void:
	if Juice.reduced_motion:
		return
	if _ripples.is_empty():
		_ripples.resize(MAX_RIPPLES)
		_ripple_age.resize(MAX_RIPPLES)
		_ripple_age.fill(RIPPLE_SECONDS)
	var slot: int = _next_ripple
	if _ripple_age[slot] < RIPPLE_SECONDS * 0.5 and _ripples[slot].z > power:
		return
	_next_ripple = (slot + 1) % MAX_RIPPLES
	var at: Vector2 = grid_point / DishGrid.CENTER - Vector2.ONE
	_ripples[slot] = Vector3(at.x, at.y, power)
	_ripple_age[slot] = 0.0


func _update_ripples(delta: float) -> void:
	if _ripples.is_empty():
		return
	var rings: PackedVector4Array = PackedVector4Array()
	for slot: int in MAX_RIPPLES:
		_ripple_age[slot] = minf(_ripple_age[slot] + delta, RIPPLE_SECONDS)
		var share: float = _ripple_age[slot] / RIPPLE_SECONDS
		var blow: Vector3 = _ripples[slot]
		var reach: float = RIPPLE_REACH * (0.25 + 0.75 * blow.z) * (1.0 - (1.0 - share) ** 2.0)
		rings.append(Vector4(blow.x, blow.y, reach, blow.z * (1.0 - share)))
	_material.set_shader_parameter("ripples", rings)


## Lamp, coils and current change during a run, a cut power line stops them for good.
func _update_hazards(delta: float) -> void:
	var hazards: DishHazards = sim.hazards
	_lamp = move_toward(_lamp, hazards.chamber.width, delta * 1.6)
	_material.set_shader_parameter("lamp_width", _lamp)
	_stand = move_toward(_stand, _stand_heat(), delta * 0.6)
	_material.set_shader_parameter("stand", _stand)
	if hazards.frost.is_active():
		var coils: PackedVector4Array = PackedVector4Array()
		coils.resize(MAX_COILS)
		for coil: int in mini(hazards.frost.heat.size(), MAX_COILS):
			coils[coil] = Vector4(
				hazards.frost.coil_x[coil] / DishGrid.CENTER - 1.0,
				hazards.frost.coil_y[coil] / DishGrid.CENTER - 1.0,
				hazards.frost.radius / DishGrid.CENTER,
				hazards.frost.heat[coil]
			)
		_material.set_shader_parameter("coils", coils)
		_cold = move_toward(_cold, 1.0 if hazards.frost.powered else 0.25, delta * 1.5)
		_material.set_shader_parameter("cold", _cold)
	if hazards.stream.is_active():
		if not Juice.reduced_motion:
			var speed: float = absf(hazards.stream.flow) * sim.spec.stream * SWIRL_SPEED
			_swirl = fmod(_swirl + delta * speed, 1.0)
		_material.set_shader_parameter("stream", sim.spec.stream * hazards.stream.spin)
		_material.set_shader_parameter("stream_phase", _swirl)


## How much of the sap burns in the veins: more and more until the dish is taken.
func _stand_heat() -> float:
	if not sim.stand.is_active() or sim.phase == DishSim.Phase.ENDED:
		return 0.0
	return (0.35 + 0.65 * sim.stand.progress()) * (1.0 if sim.stand.is_holding else 0.3)


## The square of the grid inside this control, in local pixels.
func dish_rect() -> Rect2:
	var side: float = maxf(minf(size.x, size.y) / QUAD_SCALE, 8.0)
	return Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))


func grid_to_local(grid_point: Vector2) -> Vector2:
	var rect: Rect2 = dish_rect()
	return rect.position + grid_point / float(DishGrid.SIZE) * rect.size.x + shake_offset


func local_to_grid(local_point: Vector2) -> Vector2:
	var rect: Rect2 = dish_rect()
	return (local_point - rect.position) / rect.size.x * float(DishGrid.SIZE)


## Pixels per grid cell.
func cell_size() -> float:
	return dish_rect().size.x / float(DishGrid.SIZE)


func _quad_rect() -> Rect2:
	var rect: Rect2 = dish_rect()
	return rect.grow(rect.size.x * (QUAD_SCALE - 1.0) * 0.5)


func _layout() -> void:
	var quad: Rect2 = _quad_rect()
	_surface.position = quad.position
	_surface.size = quad.size


func _upload(force: bool) -> void:
	var grid: DishGrid = sim.grid
	if not grid.dirty and not force:
		return
	grid.dirty = false
	if _image_a == null:
		_image_a = Image.create_from_data(
			DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_a
		)
		_image_b = Image.create_from_data(
			DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_b
		)
		_texture_a = ImageTexture.create_from_image(_image_a)
		_texture_b = ImageTexture.create_from_image(_image_b)
		_material.set_shader_parameter("state_a", _texture_a)
		_material.set_shader_parameter("state_b", _texture_b)
		return
	_image_a.set_data(DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_a)
	_image_b.set_data(DishGrid.SIZE, DishGrid.SIZE, false, Image.FORMAT_RGBA8, grid.tex_b)
	_texture_a.update(_image_a)
	_texture_b.update(_image_b)


## What stays the same for a whole run: palette, lamps and plate shadows.
func _apply_dish() -> void:
	_apply_colors()
	var chamber: UvChamber = sim.chamber
	_lamp = chamber.width
	_cold = 1.0 if sim.hazards.frost.is_active() else 0.0
	_stand = 0.0
	_material.set_shader_parameter("cold", _cold)
	_material.set_shader_parameter("look_edge", sim.params.look_edge)
	_material.set_shader_parameter("look_skin", sim.params.look_skin)
	_material.set_shader_parameter("stream", sim.spec.stream)
	_material.set_shader_parameter("virus", 1.0 if sim.hazards.virus.is_active() else 0.0)
	_material.set_shader_parameter("lamp_count", sim.spec.uv_lamps)
	var shadows: PackedVector3Array = PackedVector3Array()
	shadows.resize(MAX_SHADOWS)
	var count: int = mini(chamber.shadow_count(), MAX_SHADOWS)
	for index: int in count:
		var wedge: Vector3 = chamber.shadow(index)
		shadows[index] = Vector3(wedge.x, wedge.y / DishGrid.CENTER, wedge.z)
	_material.set_shader_parameter("shadows", shadows)
	_material.set_shader_parameter("shadow_count", count)


func _apply_colors() -> void:
	var dish: int = sim.spec.dish if sim != null else 0
	_material.set_shader_parameter("col_myc", Palette.mycelium(dish))
	_material.set_shader_parameter("col_hot", Palette.mycelium_hot(dish))
	_material.set_shader_parameter("col_deep", Palette.mycelium_deep(dish))
	_material.set_shader_parameter("col_agar", Palette.agar(dish))
	_material.set_shader_parameter("col_rim", Palette.glass(dish))
	_material.set_shader_parameter("col_sap", Palette.nutrient())
	_material.set_shader_parameter("col_rival", Palette.rival())
	_material.set_shader_parameter("col_anti", Palette.ANTIBIOTIC)
	_material.set_shader_parameter("col_symbiont", Palette.SYMBIONT)
	_material.set_shader_parameter("col_lamp", Palette.LAMP)
	_material.set_shader_parameter("col_heat", Palette.HEAT)
	_material.set_shader_parameter("col_sick", Palette.SICK)


func _on_setting_changed(key: StringName) -> void:
	if key == &"color_safe" or key == &"":
		_apply_colors()
	if key == &"simple_effects" or key == &"":
		_material.shader = ShaderVariant.current(SHADER)
