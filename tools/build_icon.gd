extends SceneTree
## Draws the app icon in code and writes every file the stores and launchers need into
## assets/icon. The picture itself is tools/icon_art.gd, the only file a game changes.
## Needs a real window (it renders): tools\build_icon.cmd
##
## Android shows the middle 72/108 of the adaptive layers, so the plain icon is that cut
## of foreground over background: the same picture everywhere.

const ART: String = "res://tools/icon_art.gd"
const OUT: String = "res://assets/icon"
const LAYER: int = 1536
const VISIBLE: float = 72.0 / 108.0

var _frame: int = 0
var _back: SubViewport
var _front: SubViewport


func _init() -> void:
	var script: GDScript = load(ART)
	var art: Object = script.new()
	_back = _layer(art.call("background", LAYER), false)
	_front = _layer(art.call("foreground", LAYER), true)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 8:
		return false
	var back: Image = _read(_back)
	var front: Image = _read(_front)
	_save(back, 432, "android_background")
	_save(front, 432, "android_foreground")
	_save(_monochrome(front), 432, "android_monochrome")
	var whole: Image = back.duplicate()
	whole.blend_rect(front, Rect2i(0, 0, LAYER, LAYER), Vector2i.ZERO)
	var side: int = roundi(LAYER * VISIBLE)
	@warning_ignore("integer_division")
	var corner: int = (LAYER - side) / 2
	var icon: Image = whole.get_region(Rect2i(corner, corner, side, side))
	_save(icon, 512, "icon")
	_save(icon, 192, "android_legacy")
	var ios: Image = icon.duplicate()
	ios.convert(Image.FORMAT_RGB8)
	_save(ios, 1024, "ios_1024")
	_save(front, 768, "splash")
	print("Icons written to %s" % OUT)
	return true


func _layer(content: Variant, transparent: bool) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(LAYER, LAYER)
	viewport.own_world_3d = true
	viewport.transparent_bg = transparent
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	if content is Node:
		var node: Node = content
		viewport.add_child(node)
	return viewport


func _read(viewport: SubViewport) -> Image:
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Android tints this layer with the wallpaper color and uses only its alpha.
func _monochrome(source: Image) -> Image:
	var small: Image = source.duplicate()
	small.resize(432, 432, Image.INTERPOLATE_LANCZOS)
	for y: int in small.get_height():
		for x: int in small.get_width():
			var color: Color = small.get_pixel(x, y)
			var tone: float = 0.4 + 0.6 * color.get_luminance()
			small.set_pixel(x, y, Color(1.0, 1.0, 1.0, color.a * tone))
	return small


func _save(source: Image, size: int, file: String) -> void:
	var image: Image = source.duplicate()
	if image.get_width() != size:
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.save_png("%s/%s.png" % [OUT, file])
