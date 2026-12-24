class_name RunFx
extends RefCounted
## Turns sim events into feedback: light, sparks, numbers and sounds. Rings are kept for
## danger. The picture stands still: how heavy something was shows in the colony, as a ripple
## of light through the mat. Only the fall of the last machine moves the dish (ScreenShake).

## Semitone steps of a major pentatonic scale, so a long chain climbs like a melody.
const CHAIN_NOTES: PackedInt32Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28]
const QUIET_MSEC: int = 70
## One stroke frees sap in many small steps; it is announced once.
const SURGE_QUIET_MSEC: int = 700
## The word is a lesson, not a reward: after a few times the golden veins say it alone.
const SURGE_WORDS: int = 3
const SEVER_WORD_MSEC: int = 3000
## By dish: the sound that announces a blow of the last stand, and the one of the blow.
const STAND_CUES: Array[StringName] = [
	&"queen", &"warning", &"crevasse", &"pump", &"needle", &"shift"
]
const STAND_BLOWS: Array[StringName] = [
	&"outbreak", &"flash", &"ice", &"outbreak", &"outbreak", &"power_cut"
]
## Two marks of one wave make one sound.
const CUE_MSEC: int = 500

var _overlay: DishOverlay
var _shake: ScreenShake
var _tree: SceneTree
var _last_played: Dictionary[StringName, int] = {}
var _surge_words: int = 0
var _dish: int = 0
## In the last stand only what answers a blow is worth a number or a word.
var _fighting: bool = false
## Machines of the lab that still have power.
var _lines_left: int = 0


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
	_lines_left = sim.hazards.lines.lines_left
	_dish = sim.spec.dish
	_fighting = sim.stand.is_active()
	for index: int in events.count:
		_show(events, index)
	events.clear()
	if sim.stand.is_active() and not sim.consumed:
		_beat(sim.stand.progress())


func _show(events: SimEvents, index: int) -> void:
	var at: Vector2 = events.position_at(index)
	var value: float = events.value_at(index)
	var second: Vector2 = events.second_at(index)
	match events.kind_at(index):
		SimEvents.Kind.DROP:
			_overlay.add_glow(at, 20.0, Palette.ACCENT_BRIGHT, 0.7)
			_overlay.add_sparks(at, 18, Palette.MYCELIUM_HOT, 26.0)
			Audio.play_sfx(&"drop", 0.05)
		SimEvents.Kind.NUTRIENT:
			var chain: int = int(second.x)
			var color: Color = Palette.nutrient()
			_overlay.add_glow(at, second.y * 4.5, color, 0.45)
			_overlay.add_sparks(at, 10 + mini(chain, 10) * 2, color, 24.0)
			if not _fighting:
				_overlay.add_gain(at, roundi(value), 20 + mini(chain, 8))
			if second.y >= DishLayout.CRYSTAL_RADIUS:
				_overlay.ripple(at, 0.6)
			Audio.play_sfx_pitched(&"nutrient", chain_pitch(chain))
		SimEvents.Kind.COLONY_DEAD:
			_overlay.add_glow(at, 32.0, Palette.rival(), 0.9)
			_overlay.add_sparks(at, 70, Palette.rival(), 40.0)
			_overlay.add_gain(at, roundi(value), 30)
			_overlay.ripple(at, 0.9)
			Audio.play_sfx(&"colony", 0.06)
		SimEvents.Kind.BURST:
			_overlay.add_glow(at, 18.0, Palette.SPORE, 0.4)
			_overlay.add_sparks(at, 26, Palette.SPORE, 30.0)
			_overlay.ripple(at, 0.35)
			Audio.play_sfx(&"burst", 0.09)
		SimEvents.Kind.SPORE_LAND:
			# No ring: in the light chamber rings mean danger.
			_overlay.add_sparks(at, 8, Palette.MYCELIUM_HOT, 16.0)
			_play_limited(&"land")
		SimEvents.Kind.FIZZ:
			_overlay.add_sparks(at, 6, Palette.ANTIBIOTIC, 12.0)
			_play_limited(&"fizz")
		SimEvents.Kind.PRUNE:
			_overlay.add_sparks(at, 8 + mini(int(value), 30), Palette.MYCELIUM_HOT, 28.0)
			_play_limited(&"cut")
		SimEvents.Kind.SURGE:
			_show_surge(at)
		SimEvents.Kind.SHOOT:
			_overlay.add_bead(at, second)
		SimEvents.Kind.BLOOM:
			_overlay.add_glow(at, 16.0, Palette.nutrient(), 0.6)
			_play_limited(&"bloom")
		SimEvents.Kind.FLASH_MARK:
			Audio.play_sfx(&"warning")
		SimEvents.Kind.FLASH:
			_overlay.add_glow(at, second.x * 1.4, Palette.LAMP.lightened(0.4), 0.9)
			_overlay.add_sparks(at, 40, Palette.glass(DishDefs.DISH_UV), 46.0)
			Audio.play_sfx(&"flash")
		SimEvents.Kind.ESCAPE:
			_word(at, "FX_ESCAPE", Palette.SPORE)
			_overlay.add_glow(at, 26.0, Palette.SPORE, 0.6)
		SimEvents.Kind.ZAP:
			_overlay.add_zap(at, second)
			_play_limited(&"zap")
		SimEvents.Kind.JUMP:
			_overlay.add_sparks(at, 3, Palette.SPORE, 8.0)
		SimEvents.Kind.BURN:
			_overlay.add_sparks(at, 3, Palette.LAMP, 10.0)
		SimEvents.Kind.BITE:
			_overlay.add_sparks(at, 4, Palette.rival(), 10.0)
			_play_limited(&"bite")
		_:
			_show_hazard(events, index)


## What only the later dishes know: ice, swimmers, the virus and the machines of the lab.
func _show_hazard(events: SimEvents, index: int) -> void:
	var at: Vector2 = events.position_at(index)
	var value: float = events.value_at(index)
	var second: Vector2 = events.second_at(index)
	match events.kind_at(index):
		SimEvents.Kind.ICE_SEED:
			_overlay.add_sparks(at, 8, Palette.ICE, 14.0)
			_play_limited(&"frost")
		SimEvents.Kind.ICE_BREAK:
			_overlay.add_sparks(at, 14 + mini(int(value) / 4, 50), Palette.ICE, 44.0)
			_overlay.add_glow(at, second.x * 2.0, Palette.ICE, 0.4)
			_play_limited(&"ice")
		SimEvents.Kind.PUMP:
			# The current turns in the picture itself (dish.gdshader).
			Audio.play_sfx(&"pump")
		SimEvents.Kind.FEED:
			_overlay.add_glow(at, 9.0, Palette.nutrient(), 0.6)
			_play_limited(&"land")
		SimEvents.Kind.SWIMMER_IN:
			_overlay.add_ring(at, 7.0, Palette.rival(), 0.5)
		SimEvents.Kind.GRAZE:
			_overlay.add_sparks(at, 5, Palette.rival(), 12.0)
			_play_limited(&"bite")
		SimEvents.Kind.SWIMMER_DEAD:
			_overlay.add_sparks(at, 26, Palette.rival(), 34.0)
			_overlay.add_glow(at, 14.0, Color.WHITE, 0.3)
			_overlay.add_gain(at, roundi(value), 22)
			_play_limited(&"squish")
		SimEvents.Kind.NEEDLE:
			Audio.play_sfx(&"needle")
		SimEvents.Kind.OUTBREAK:
			_overlay.add_ring(at, 14.0, Palette.SICK, 0.6)
			_overlay.add_sparks(at, 24, Palette.SICK, 26.0)
			Audio.play_sfx(&"outbreak")
		SimEvents.Kind.ROT:
			_overlay.add_sparks(at, 3, Palette.SICK, 9.0)
			_play_limited(&"rot")
		SimEvents.Kind.CURED:
			_word(at, "FX_CURED", Palette.SPORE)
			_overlay.add_glow(at, second.x * 2.4, Palette.SPORE, 0.6)
			_overlay.ripple(at, 0.6)
		SimEvents.Kind.LINE_CUT:
			var color: Color = HazardLayer.machine_color(int(second.x))
			_word(at, "FX_LINE", color)
			_overlay.add_glow(at, 40.0, color, 1.1)
			_overlay.add_sparks(at, 90, color, 60.0)
			_overlay.ripple(at, 1.0)
			if _lines_left == 0 and _shake.swing():
				HitStop.trigger(_tree, 0.09)
			Audio.play_sfx(&"power_cut")
		SimEvents.Kind.MORTAR:
			_overlay.add_glow(at, second.x * 3.0, Palette.SPORE, 0.5)
			_overlay.add_sparks(at, 34, Palette.SPORE, 34.0)
			_overlay.ripple(at, 0.6)
			Audio.play_sfx(&"stamp", 0.1)
		_:
			_show_strain(events, index)


## The pipette of the lab and the strains it drops.
func _show_strain(events: SimEvents, index: int) -> void:
	var at: Vector2 = events.position_at(index)
	var value: float = events.value_at(index)
	match events.kind_at(index):
		SimEvents.Kind.STRAIN_MARK:
			Audio.play_sfx(&"warning")
		SimEvents.Kind.STRAIN_LAND:
			_overlay.add_ring(at, 22.0, Palette.rival(), 0.7)
			_overlay.add_sparks(at, 50, Palette.rival(), 44.0)
			Audio.play_sfx(&"outbreak")
		SimEvents.Kind.CAUGHT:
			_word(at, "FX_CAUGHT", Palette.SPORE)
			_overlay.add_gain(at + Vector2(0.0, 8.0), roundi(value), 26)
			_overlay.add_glow(at, 30.0, Palette.SPORE, 0.6)
			_overlay.add_sparks(at, 40, Palette.SPORE, 40.0)
			_overlay.ripple(at, 0.8)
			Audio.play_sfx(&"stamp", 0.1)
		SimEvents.Kind.SEVER:
			_overlay.add_sparks(at, 10 + mini(int(value / 6.0), 40), Palette.rival(), 34.0)
			_play_limited(&"squish")
			if value > 90.0 and _is_due(&"sever_word", SEVER_WORD_MSEC):
				_word(at, "FX_SEVER", Palette.rival().lightened(0.5))
		_:
			_show_climax(events, index)


## The turns of the machines in the lab, the last stand and the stores of a hoarder.
func _show_climax(events: SimEvents, index: int) -> void:
	var at: Vector2 = events.position_at(index)
	var value: float = events.value_at(index)
	match events.kind_at(index):
		SimEvents.Kind.SHIFT:
			var change: int = int(events.second_at(index).x)
			var color: Color = HazardLayer.machine_color(int(value))
			if change == LabShifts.Change.ENDED:
				return
			var starts: bool = change == LabShifts.Change.STARTED
			_overlay.add_glow(at, 46.0 if starts else 26.0, color, 0.8)
			_overlay.add_sparks(at, 40 if starts else 14, color, 40.0)
			Audio.play_sfx_pitched(&"shift", (1.0 if starts else 0.75) * (1.0 + 0.12 * value))
		SimEvents.Kind.STAND:
			# The panel says it in words, the dish answers with one wave through the mat.
			_overlay.ripple(at, 1.0)
			Audio.play_sfx(&"stand")
		SimEvents.Kind.STAND_MARK:
			var cue: StringName = STAND_CUES[_dish]
			if _is_due(cue, CUE_MSEC):
				Audio.play_sfx(cue, 0.06)
		SimEvents.Kind.STAND_BLOW:
			_overlay.add_glow(at, events.second_at(index).x * 1.6, Palette.negative(), 0.7)
			_overlay.add_sparks(at, 34, Palette.negative(), 34.0)
			_overlay.ripple(at, 0.8)
			Audio.play_sfx(STAND_BLOWS[_dish], 0.06)
		SimEvents.Kind.STAND_PARRY:
			_overlay.add_glow(at, 24.0, Palette.SPORE, 0.6)
			_overlay.add_gain(at, roundi(value), 28)
			_overlay.ripple(at, 0.7)
			Audio.play_sfx(&"parry", 0.05)
		SimEvents.Kind.STAND_FURY:
			var pay: float = 1.0 + StandAssault.FURY_PAY * value
			var rage: String = _overlay.tr("FX_FURY").format({"pay": String.num(pay, 1)})
			var middle: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
			# Above the number that the same blow pays.
			var spot: Vector2 = middle + (at - middle).limit_length(46.0) - Vector2(0.0, 11.0)
			_overlay.add_text(spot, rage, Palette.negative().lightened(0.35), 30)
			Audio.play_sfx_pitched(&"stand", 1.0 + 0.08 * value)
		SimEvents.Kind.STORE:
			_overlay.add_glow(at, 20.0, Palette.nutrient(), 0.5)
			_overlay.add_sparks(at, 30, Palette.nutrient(), 36.0)
			_overlay.add_gain(at, roundi(value), 26)
			Audio.play_sfx_pitched(&"nutrient", 1.5)


## The heart of the last stand beats faster the closer the ring is to closing.
func _beat(progress: float) -> void:
	if _is_due(&"heart", int(lerpf(860.0, 360.0, progress))):
		Audio.play_sfx_pitched(&"heart", 1.0 + 0.3 * progress)


## A cut through old veins pays off: say it, flash it, let the sap run.
func _show_surge(at: Vector2) -> void:
	var sap: Color = Palette.ACCENT_BRIGHT
	_overlay.add_glow(at, 18.0, sap, 0.4)
	_overlay.add_sparks(at, 12, sap, 34.0)
	if not _is_due(&"surge", SURGE_QUIET_MSEC):
		return
	Audio.play_sfx(&"surge", 0.06)
	if _surge_words < SURGE_WORDS and not _fighting:
		_surge_words += 1
		_word(at, "FX_SURGE", sap)


func _word(at: Vector2, key: String, color: Color) -> void:
	_overlay.add_text(at, _overlay.tr(key), color, 30)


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
