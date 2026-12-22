class_name Grain
extends RefCounted
## The noise patterns of the shaders: fibers of the mat, cloudy agar, the grain of a bench.
## The engine paints a new one while a frame waits for it. So every pattern is made once, and
## the boot screen asks for all of them before anybody sees a frame stand still.

## Frequency and octaves of every pattern the game uses.
const ALL: PackedVector2Array = [
	Vector2(0.02, 3.0), Vector2(0.09, 2.0), Vector2(0.02, 4.0), Vector2(0.03, 4.0)
]
const SIDE: int = 256

static var _made: Dictionary[Vector2, NoiseTexture2D] = {}


static func pattern(frequency: float, octaves: int) -> NoiseTexture2D:
	var key: Vector2 = Vector2(frequency, float(octaves))
	if not _made.has(key):
		_made[key] = _paint(frequency, octaves)
	return _made[key]


static func _paint(frequency: float, octaves: int) -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.seed = 11
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.width = SIDE
	texture.height = SIDE
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture
