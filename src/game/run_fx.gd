class_name RunFx
extends RefCounted
## Turns sim events into feedback: rings, sparks, numbers, sounds, shake and hit-stop.

## Semitone steps of a major pentatonic scale, so a long chain climbs like a melody.
const CHAIN_NOTES: PackedInt32Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28]
const QUIET_MSEC: int = 70
## One stroke frees sap in many small steps; it is announced once.
const SURGE_QUIET_MSEC: int = 700
## The word itself only now and then, it covers the dish.
const SURGE_WORD_MSEC: int = 9000

var _overlay: DishOverlay
var _shake: ScreenShake
var _tree: SceneTree
var _last_played: Dictionary[StringName, int] = {}


func _init(overlay: DishOverlay, shake: ScreenShake, tree: SceneTree) -> void:
	_overlay = overlay
	_shake = shake
	_tree = tree


## Pitch of the nutrient pop for a chain length, rising along the scale.
static func chain_pitch(chain: int) -> float:
	var step: int = clampi(chain - 1, 0, CHAIN_NOTES.size() - 1)
	return pow(2.0, float(CHAIN_NOTES[step]) / 12.0)


func consume(sim: DishSim) -> void:
	var events: SimEvents = sim.events
	for index: int in events.count:
		_show(events, index)
	events.clear()


func _show(events: SimEvents, index: int) -> void:
	var at: Vector2 = events.position_at(index)
	var value: float = events.value_at(index)
	var second: Vector2 = events.second_at(index)
	match events.kind_at(index):
		SimEvents.Kind.DROP:
			_overlay.add_ring(at, 16.0, Palette.ACCENT_BRIGHT, 0.7)
			_overlay.add_sparks(at, 18, Palette.MYCELIUM_HOT, 26.0)
			_shake.add_trauma(0.3)
			Audio.play_sfx(&"drop")
		SimEvents.Kind.NUTRIENT:
			var chain: int = int(second.x)
			var color: Color = Palette.nutrient()
			_overlay.add_ring(at, second.y * 4.5, color, 0.55)
			_overlay.add_sparks(at, 10 + mini(chain, 10) * 2, color, 24.0)
			_overlay.add_text(at, "+%d" % roundi(value), color, 26 + mini(chain, 8) * 3)
			_shake.add_trauma(0.12 + 0.03 * float(mini(chain, 8)))
			if second.y >= DishLayout.CRYSTAL_RADIUS:
				HitStop.trigger(_tree, 0.05)
				_overlay.add_ring(at, 26.0, Color.WHITE, 0.7)
			Audio.play_sfx_pitched(&"nutrient", chain_pitch(chain))
		SimEvents.Kind.COLONY_DEAD:
			_overlay.add_ring(at, 34.0, Palette.rival(), 0.9)
			_overlay.add_ring(at, 20.0, Color.WHITE, 0.6)
			_overlay.add_sparks(at, 70, Palette.rival(), 40.0)
			_overlay.add_text(at, "+%d" % roundi(value), Palette.nutrient(), 44)
			_shake.add_trauma(0.75)
			HitStop.trigger(_tree, 0.08)
			Audio.play_sfx(&"colony")
		SimEvents.Kind.BURST:
			_overlay.add_ring(at, 11.0, Palette.SPORE, 0.5)
			_overlay.add_sparks(at, 26, Palette.SPORE, 30.0)
			_shake.add_trauma(0.35)
			Audio.play_sfx(&"burst", 0.05)
		SimEvents.Kind.SPORE_LAND:
			# No ring: in the light chamber rings mean danger.
			_overlay.add_sparks(at, 8, Palette.MYCELIUM_HOT, 16.0)
			_play_limited(&"land")
		SimEvents.Kind.FIZZ:
			_overlay.add_sparks(at, 6, Palette.ANTIBIOTIC, 12.0)
			_play_limited(&"fizz")
		SimEvents.Kind.PRUNE:
			_overlay.add_sparks(at, 8 + mini(int(value), 30), Palette.MYCELIUM_HOT, 28.0)
			_shake.add_trauma(0.15)
			_play_limited(&"cut")
		SimEvents.Kind.SURGE:
			_show_surge(at)
		SimEvents.Kind.SHOOT:
			_overlay.add_bead(at, second)
		SimEvents.Kind.BLOOM:
			_overlay.add_ring(at, 12.0, Palette.nutrient(), 0.6)
			_play_limited(&"bloom")
		SimEvents.Kind.FLASH_MARK:
			_overlay.add_ring(at, second.x * 1.6, Palette.negative(), 0.5)
			Audio.play_sfx(&"warning")
		SimEvents.Kind.FLASH:
			_overlay.add_ring(at, second.x * 1.5, Color.WHITE, 0.6)
			_overlay.add_ring(at, second.x, Palette.LAMP.lightened(0.4), 0.9)
			_overlay.add_sparks(at, 60, Palette.glass(1), 46.0)
			_shake.add_trauma(0.4)
			Audio.play_sfx(&"flash")
		SimEvents.Kind.ESCAPE:
			_word(at, "FX_ESCAPE", Palette.SPORE)
			_overlay.add_ring(at, 20.0, Palette.SPORE, 0.6)
			HitStop.trigger(_tree, 0.05)
		SimEvents.Kind.ZAP:
			_overlay.add_zap(at, second)
			_play_limited(&"zap")
		SimEvents.Kind.JUMP:
			_overlay.add_ring(at, 4.0, Palette.SPORE, 0.3)
		SimEvents.Kind.BURN:
			_overlay.add_sparks(at, 3, Palette.LAMP, 10.0)
		SimEvents.Kind.BITE:
			_overlay.add_sparks(at, 4, Palette.rival(), 10.0)
			_play_limited(&"bite")


## A cut through old veins pays off: say it, flash it, let the sap run.
func _show_surge(at: Vector2) -> void:
	var sap: Color = Palette.ACCENT_BRIGHT
	_overlay.add_ring(at, 12.0, sap, 0.5)
	_overlay.add_sparks(at, 12, sap, 34.0)
	_shake.add_trauma(0.12)
	if not _is_due(&"surge", SURGE_QUIET_MSEC):
		return
	HitStop.trigger(_tree, 0.035)
	Audio.play_sfx(&"surge")
	if _is_due(&"surge_word", SURGE_WORD_MSEC):
		_word(at, "FX_SURGE", sap)


func _word(at: Vector2, key: String, color: Color) -> void:
	_overlay.add_text(at, _overlay.tr(key), color, 38)


## Skips a sound that just played, so twenty events in one tick are not twenty sounds.
func _play_limited(sound: StringName) -> void:
	if _is_due(sound, QUIET_MSEC):
		Audio.play_sfx(sound, 0.08)


func _is_due(effect: StringName, quiet_msec: int) -> bool:
	var now: int = Time.get_ticks_msec()
	var last: int = _last_played.get(effect, -quiet_msec)
	if now - last < quiet_msec:
		return false
	_last_played[effect] = now
	return true
