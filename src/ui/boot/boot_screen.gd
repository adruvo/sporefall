class_name BootScreen
extends Control
## The first picture of the game: a dish in which a colony grows while everything else is
## loaded behind it. The scripts and shaders of the menu and of the game took two seconds
## with a frozen window; now they load on another thread and this keeps moving.
##
## This script must stay small: whatever it names is loaded before the first picture.

const SCENES: PackedStringArray = [
	"res://src/ui/main_menu/main_menu.tscn", "res://src/game/game.tscn"
]
const SHADERS: PackedStringArray = [
	"res://src/game/dish.gdshader", "res://src/ui/lab/bench.gdshader"
]
## What the menu needs.
const FIRST: PackedStringArray = [
	"res://src/ui/main_menu/main_menu.tscn",
	"res://src/game/dish.gdshader",
	"res://src/ui/lab/bench.gdshader"
]
const MIN_SECONDS: float = 0.7
const SPLASH: String = "res://assets/icon/splash.png"
## Radius of the ring as a share of the picture.
const RIM: float = 0.345

## Keeps the menu, so the way back from a dish never loads from the disk. The game goes on
## loading behind the menu and stays with the loader.
static var kept: Resource

var _splash: Texture2D
var _time: float = 0.0
var _shown: float = 0.0
var _warm: int = 0
var _grain: int = 0
## Every text of the menu with the letters it needs, painted ahead one per frame.
var _texts: Array[Control] = []
var _leaving: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The icons are not imported. The engine packs the splash as a plain file for itself.
	var picture: Image = Image.new()
	if picture.load_png_from_buffer(FileAccess.get_file_as_bytes(SPLASH)) == OK:
		_splash = ImageTexture.create_from_image(picture)
	if DevTools.skips_boot():
		# Scripts that drive the game expect the menu at once.
		_open_menu.call_deferred()
		return
	for path: String in FIRST + PackedStringArray([SCENES[1]]):
		ResourceLoader.load_threaded_request(path)


func _process(delta: float) -> void:
	_time += minf(delta, 0.05)
	queue_redraw()
	if _leaving or DevTools.skips_boot():
		return
	var share: float = _progress()
	_shown = move_toward(_shown, share, delta * 1.8)
	if share < 1.0:
		return
	if _warm < SHADERS.size():
		_warm_up(SHADERS[_warm])
		_warm += 1
		return
	if _grain < Grain.ALL.size():
		Grain.pattern(Grain.ALL[_grain].x, int(Grain.ALL[_grain].y))
		_grain += 1
		return
	if kept == null:
		kept = ResourceLoader.load_threaded_get(SCENES[0])
		SoftBrush.texture()
		_collect_texts()
		return
	if not _texts.is_empty():
		var twin: Control = _texts.pop_back()
		_warm_text(twin)
		return
	if _time >= MIN_SECONDS and _shown >= 1.0:
		_leaving = true
		_open_menu()


## Share of the files that are ready, 0 to 1. A file that cannot be loaded does not stop the
## start: the menu then loads it the ordinary way and reports what is wrong.
func _progress() -> float:
	var total: float = 0.0
	for path: String in FIRST:
		var part: Array = []
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			path, part
		)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var done: float = part[0]
			total += clampf(done, 0.0, 0.99)
		else:
			total += 1.0
	return total / float(FIRST.size())


## The driver builds a shader when it is drawn for the first time. Two pixels are enough.
func _warm_up(path: String) -> void:
	var shader: Shader = load(path)
	var material_used: ShaderMaterial = ShaderMaterial.new()
	material_used.shader = ShaderVariant.current(shader)
	var pixel: ColorRect = ColorRect.new()
	pixel.size = Vector2(2.0, 2.0)
	pixel.material = material_used
	pixel.show_behind_parent = true
	add_child(pixel)


func _collect_texts() -> void:
	if not kept is PackedScene:
		return
	var menu: Node = (kept as PackedScene).instantiate()
	for kind: String in ["Label", "Button"]:
		for found: Node in menu.find_children("*", kind, true, false):
			var twin: Control = found.duplicate(0) as Control
			twin.unique_name_in_owner = false
			_texts.append(twin)
	menu.free()


## Letters are painted when a text is drawn for the first time. All texts of the menu in one
## frame were a hitch of a tenth of a second, so each gets a frame here, where nobody sees it.
func _warm_text(twin: Control) -> void:
	twin.show()
	twin.show_behind_parent = true
	twin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	twin.focus_mode = Control.FOCUS_NONE
	add_child(twin)


func _open_menu() -> void:
	if get_tree().current_scene == self and not SceneRouter.is_transitioning:
		get_tree().change_scene_to_file(SCENES[0])


## The same picture as the splash of the window, at the same size, so nothing jumps when the
## first frame comes. A ring of growth around the glass says how far the start is.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.024, 0.027))
	var middle: Vector2 = size * 0.5
	var zoom: float = get_viewport().get_final_transform().get_scale().x
	var width: float = float(_splash.get_width()) if _splash != null else 768.0
	var side: float = width / maxf(zoom, 0.01)
	var radius: float = side * RIM
	for halo: int in 6:
		var reach: float = radius * (1.1 + 0.09 * float(halo)) * (1.0 + 0.02 * sin(_time * 3.0))
		draw_circle(middle, reach, Color(Palette.MYCELIUM, 0.02 * _shown), true, -1.0, true)
	if _splash != null:
		var corner: Vector2 = middle - Vector2.ONE * side * 0.5
		draw_texture_rect(_splash, Rect2(corner, Vector2.ONE * side), false)
	draw_arc(
		middle, radius, 0.0, TAU, 96, Color(Palette.OUTLINE, minf(_time * 4.0, 1.0)), 7.0, true
	)
	if _shown > 0.01:
		var from: float = -PI * 0.5
		draw_arc(middle, radius, from, from + TAU * _shown, 96, Palette.MYCELIUM, 7.0, true)
		var head: Vector2 = middle + Vector2.RIGHT.rotated(from + TAU * _shown) * radius
		draw_circle(head, 9.0, Palette.MYCELIUM_HOT, true, -1.0, true)
