extends Node
## Plays sounds through pooled players on the SFX and UI buses and one music player.
## Buttons get hover and click sounds automatically. No game rules here.
##
## Building the layered effects and the two beds takes about a second, so it happens on a
## worker thread. Until it is done those sounds are silent; interface sounds work at once.

## What a phone does with its vibrator next to a sound.
const HAPTICS: Dictionary[StringName, Haptics.Kind] = {
	&"drop": Haptics.Kind.LIGHT,
	&"burst": Haptics.Kind.HEAVY,
	&"colony": Haptics.Kind.LIGHT,
	&"buy": Haptics.Kind.LIGHT,
	&"surge": Haptics.Kind.MEDIUM,
	&"takeover": Haptics.Kind.HEAVY,
	&"time_up": Haptics.Kind.HEAVY,
}
const SFX_PLAYERS: int = 12
const UI_PLAYERS: int = 4
const MUSIC_FADE_SECONDS: float = 0.6

var _streams: Dictionary[StringName, AudioStream] = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _next_sfx: int = 0
var _next_ui: int = 0
var _music: AudioStreamPlayer
## Second bed, louder the more of the dish is covered.
var _growth: AudioStreamPlayer
var _growth_level: float = 0.0
## More recordings of the frequent sounds, and the one that played last.
var _takes: Dictionary[StringName, Array] = {}
var _last_take: Dictionary[StringName, int] = {}
var _task: int = -1
var _built: Dictionary[StringName, AudioStream] = {}
var _wants_ambience: bool = false
var _ui_quiet_until_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(&"Music")
	_ensure_bus(&"SFX")
	_ensure_bus(&"UI")
	for index: int in SFX_PLAYERS:
		_sfx_players.append(_make_player(&"SFX"))
	for index: int in UI_PLAYERS:
		_ui_players.append(_make_player(&"UI"))
	_music = _make_player(&"Music")
	_growth = _make_player(&"Music")
	_add_limiter()
	register(&"ui_hover", SfxSynth.hover())
	register(&"ui_click", SfxSynth.click())
	register(&"ui_confirm", SfxSynth.confirm())
	register(&"ui_back", SfxSynth.back())
	register(&"ui_error", SfxSynth.error())
	get_tree().node_added.connect(_on_node_added)
	_task = WorkerThreadPool.add_task(_build_sounds, false, "Sound synthesis")


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish_loading()
	if _growth.playing:
		var wanted: float = linear_to_db(maxf(_growth_level, 0.001))
		_growth.volume_db = move_toward(_growth.volume_db, wanted, delta * 30.0)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## True once every generated sound can be played.
func is_loaded() -> bool:
	return _task < 0


## Takes over what the worker built, waiting for it if it is not done yet.
func finish_loading() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	# Register real streams over the same names to replace a generated sound.
	for sound: StringName in _built:
		if not _streams.has(sound):
			register(sound, _built[sound])
	_built.clear()
	if _wants_ambience:
		play_ambience()


func _build_sounds() -> void:
	_built = GameSounds.build()
	_takes = GameSounds.takes()
	_built[&"ambience"] = SfxSynth.ambient_loop()
	_built[&"growth"] = SfxSynth.growth_loop()


func register(sound: StringName, stream: AudioStream) -> void:
	_streams[sound] = stream


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


func play_sfx(sound: StringName, pitch_variation: float = 0.0) -> void:
	_next_sfx = _play(_sfx_players, _next_sfx, sound, pitch_variation)
	if HAPTICS.has(sound):
		Haptics.play(HAPTICS[sound])


func play_ui(sound: StringName) -> void:
	if Time.get_ticks_msec() < _ui_quiet_until_msec:
		return
	_next_ui = _play(_ui_players, _next_ui, sound, 0.0)


## Plays a sound at an exact pitch, for chains that climb a scale.
func play_sfx_pitched(sound: StringName, pitch_scale: float) -> void:
	if not _streams.has(sound):
		_warn_unknown(sound)
		return
	var player: AudioStreamPlayer = _sfx_players[_next_sfx]
	player.stream = _pick_take(sound)
	player.pitch_scale = clampf(pitch_scale, 0.25, 4.0)
	player.play()
	_next_sfx = (_next_sfx + 1) % _sfx_players.size()


## Starts the two beds once, as soon as they are built.
func play_ambience() -> void:
	_wants_ambience = true
	if not _streams.has(&"ambience"):
		return
	play_music(_streams[&"ambience"])
	if not _growth.playing:
		_growth.stream = _streams[&"growth"]
		_growth.volume_db = -60.0
		_growth.play()


## How present the second bed is, 0 to 1. Follows the covered share of the dish.
func set_growth(level: float) -> void:
	_growth_level = clampf(level, 0.0, 1.0)


## Silences UI sounds briefly, used when a screen moves focus by itself.
func quiet_ui(seconds: float = 0.15) -> void:
	_ui_quiet_until_msec = Time.get_ticks_msec() + int(seconds * 1000.0)


func play_music(stream: AudioStream) -> void:
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", 0.0, MUSIC_FADE_SECONDS)


func stop_music() -> void:
	_wants_ambience = false
	_growth.stop()
	var tween: Tween = create_tween()
	tween.tween_property(_music, "volume_db", -40.0, MUSIC_FADE_SECONDS)
	tween.tween_callback(_music.stop)


func _play(
	players: Array[AudioStreamPlayer], next: int, sound: StringName, pitch_variation: float
) -> int:
	if not _streams.has(sound):
		_warn_unknown(sound)
		return next
	var player: AudioStreamPlayer = players[next]
	player.stream = _pick_take(sound)
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	return (next + 1) % players.size()


## Never the same recording twice in a row.
func _pick_take(sound: StringName) -> AudioStream:
	if not is_loaded() or not _takes.has(sound):
		return _streams[sound]
	var made: Array = _takes[sound]
	var last: int = _last_take.get(sound, 0)
	var next: int = (last + randi_range(1, made.size())) % (made.size() + 1)
	_last_take[sound] = next
	return _streams[sound] if next == 0 else made[next - 1]


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _warn_unknown(sound: StringName) -> void:
	if is_loaded():
		push_warning("Unknown sound: %s" % sound)


## Twelve effects at once over two beds can add up past full scale. The limiter catches it.
func _add_limiter() -> void:
	for index: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, index) is AudioEffectHardLimiter:
			return
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.6
	AudioServer.add_bus_effect(0, limiter)


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, &"Master")


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node
		# A button that moves to another parent enters the tree a second time.
		if button.pressed.is_connected(play_ui.bind(&"ui_click")):
			return
		button.focus_entered.connect(play_ui.bind(&"ui_hover"))
		button.mouse_entered.connect(play_ui.bind(&"ui_hover"))
		button.pressed.connect(play_ui.bind(&"ui_click"))
