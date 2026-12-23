class_name GameSounds
extends RefCounted
## The named effects of the game, each layered from the voices of SfxSynth and brought to
## its own peak level. Frequent sounds sit low, rare big ones sit high.

## Loudest sample of each effect. Keep all of them below 0.75: several play at once.
const PEAKS: Dictionary[StringName, float] = {
	&"nutrient": 0.36,
	&"drop": 0.5,
	&"cut": 0.34,
	&"surge": 0.42,
	&"burst": 0.5,
	&"land": 0.22,
	&"fizz": 0.18,
	&"bite": 0.16,
	&"colony": 0.6,
	&"zap": 0.2,
	&"bloom": 0.3,
	&"warning": 0.3,
	&"flash": 0.5,
	&"tick": 0.2,
	&"time_up": 0.36,
	&"buy": 0.36,
	&"count": 0.16,
	&"takeover": 0.66,
	&"stamp": 0.6,
	&"fruit": 0.24,
	&"ice": 0.36,
	&"frost": 0.14,
	&"pump": 0.32,
	&"squish": 0.34,
	&"needle": 0.34,
	&"outbreak": 0.42,
	&"rot": 0.12,
	&"power_cut": 0.6,
	&"glass": 0.62,
	&"turn": 0.3,
	&"stand": 0.6,
	&"heart": 0.42,
	&"shift": 0.36,
	&"queen": 0.5,
	&"crevasse": 0.42,
	&"parry": 0.44,
}

## Sounds that come many times in a run, each made in several takes.
const FREQUENT: Array[StringName] = [
	&"nutrient",
	&"cut",
	&"burst",
	&"land",
	&"fizz",
	&"bite",
	&"zap",
	&"bloom",
	&"fruit",
	&"ice",
	&"squish",
	&"rot",
]
const TAKES: int = 4


static func build() -> Dictionary[StringName, AudioStream]:
	var sounds: Dictionary[StringName, AudioStream] = {}
	for sound: StringName in PEAKS:
		var buffer: PackedFloat32Array = SfxSynth.normalize(_layers(sound), PEAKS[sound])
		sounds[sound] = SfxSynth.to_stream(buffer)
	return sounds


## The other takes of the frequent sounds, at the same level as the first one.
static func takes() -> Dictionary[StringName, Array]:
	var result: Dictionary[StringName, Array] = {}
	for sound: StringName in FREQUENT:
		var made: Array[AudioStream] = []
		for take: int in range(1, TAKES):
			SfxSynth.take = take
			var buffer: PackedFloat32Array = SfxSynth.normalize(_layers(sound), PEAKS[sound])
			made.append(SfxSynth.to_stream(buffer))
		result[sound] = made
	SfxSynth.take = 0
	return result


static func _layers(sound: StringName) -> PackedFloat32Array:
	match sound:
		&"nutrient", &"land", &"bite", &"fizz", &"tick", &"count", &"zap", &"bloom":
			return _small(sound)
		&"cut", &"surge", &"burst", &"drop":
			return _verbs(sound)
		&"ice", &"frost", &"pump", &"squish", &"needle", &"outbreak", &"rot":
			return _hazards(sound)
		&"queen", &"crevasse", &"parry":
			return _stand(sound)
		&"stamp", &"fruit", &"power_cut", &"glass", &"turn", &"stand", &"heart", &"shift":
			return _finale(sound)
	return _moments(sound)


## The enemies of the later dishes.
static func _hazards(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(0.5)
	match sound:
		&"ice":
			# A crack and a handful of splinters that fall.
			SfxSynth.swish(mix, 0.0, 0.05, 6500.0, 2500.0, 1.0, 0.4, 0.02)
			for chip: int in 6:
				var freq: float = [2093.0, 2637.0, 1760.0, 3136.0, 2349.0, 2794.0][chip]
				SfxSynth.pluck(
					mix, 0.03 + 0.045 * float(chip), freq, 0.16, 0.4 - 0.04 * float(chip)
				)
		&"frost":
			SfxSynth.swish(mix, 0.0, 0.45, 7000.0, 4200.0, 0.8, 0.8, 0.4)
			SfxSynth.pluck(mix, 0.1, 2793.8, 0.2, 0.2)
		&"pump":
			SfxSynth.pluck(mix, 0.0, 65.4, 0.4, 1.0, 1.5)
			SfxSynth.swish(mix, 0.05, 0.4, 300.0, 900.0, 0.8, 0.6, 0.5)
		&"squish":
			mix = SfxSynth.silence(0.26)
			SfxSynth.swish(mix, 0.0, 0.09, 1400.0, 280.0, 1.0, 0.5, 0.05, 9)
			SfxSynth.pluck(mix, 0.02, 174.6, 0.2, 0.8, 2.4)
		&"needle":
			SfxSynth.swish(mix, 0.0, 0.3, 3200.0, 6800.0, 0.5, 0.85, 0.7)
			SfxSynth.pluck(mix, 0.02, 1244.5, 0.3, 0.5)
			SfxSynth.pluck(mix, 0.2, 1174.7, 0.28, 0.5)
		&"outbreak":
			SfxSynth.pluck(mix, 0.0, 92.5, 0.45, 1.0, 0.6)
			SfxSynth.pluck(mix, 0.06, 98.0, 0.4, 0.8, 0.6)
			SfxSynth.swish(mix, 0.0, 0.4, 500.0, 1500.0, 0.6, 0.6, 0.5, 13)
		&"rot":
			mix = SfxSynth.silence(0.18)
			SfxSynth.swish(mix, 0.0, 0.15, 900.0, 200.0, 1.0, 0.5, 0.1, 31)
	return mix


## What a dish says and hears in its last stand.
static func _stand(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(0.9)
	match sound:
		&"queen":
			# Something heavy with many legs: a growl of two close notes and a dry rattle.
			SfxSynth.pluck(mix, 0.0, 61.7, 0.8, 1.2, 1.6)
			SfxSynth.pluck(mix, 0.02, 65.4, 0.8, 1.0, 1.6)
			for leg: int in 7:
				var at: float = 0.12 + 0.055 * float(leg)
				SfxSynth.swish(mix, at, 0.03, 2600.0, 1100.0, 0.5, 0.7, 0.05, 17 + leg)
		&"crevasse":
			# Old ice under load: a deep groan, then one long crack that runs away.
			SfxSynth.pluck(mix, 0.0, 82.4, 0.6, 1.0, 0.6)
			SfxSynth.swish(mix, 0.1, 0.1, 5200.0, 1400.0, 0.9, 0.4, 0.02)
			SfxSynth.swish(mix, 0.24, 0.5, 3800.0, 900.0, 0.5, 0.6, 0.05, 11)
			SfxSynth.pluck(mix, 0.26, 1568.0, 0.4, 0.3)
		&"parry":
			# The one good sound among the bad ones: a thump and a fifth that rings.
			SfxSynth.pluck(mix, 0.0, 98.0, 0.3, 1.1, 2.4)
			SfxSynth.pluck(mix, 0.02, 587.3, 0.5, 0.6)
			SfxSynth.pluck(mix, 0.09, 880.0, 0.6, 0.6)
	return mix


## The celebration, the last dish and the turning of a fork.
static func _finale(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(0.6)
	match sound:
		&"stamp":
			SfxSynth.pluck(mix, 0.0, 55.0, 0.5, 1.3, 3.5)
			SfxSynth.swish(mix, 0.0, 0.06, 2200.0, 500.0, 1.0, 0.4, 0.02)
			SfxSynth.pluck(mix, 0.02, 196.0, 0.25, 0.5, 1.4)
		&"fruit":
			mix = SfxSynth.silence(0.2)
			SfxSynth.pluck(mix, 0.0, 523.25, 0.18, 0.8, 0.5)
			SfxSynth.swish(mix, 0.02, 0.12, 900.0, 3000.0, 0.4, 0.6, 0.3)
		&"power_cut":
			# The hum of a machine runs down, then a relay falls.
			mix = SfxSynth.silence(1.1)
			SfxSynth.swish(mix, 0.0, 0.12, 6500.0, 900.0, 1.0, 0.3, 0.02)
			SfxSynth.pluck(mix, 0.0, 220.0, 0.9, 0.9, 3.0)
			SfxSynth.pluck(mix, 0.05, 110.0, 1.0, 0.9, 3.0)
			SfxSynth.swish(mix, 0.7, 0.05, 1600.0, 500.0, 0.7, 0.5)
		&"glass":
			mix = SfxSynth.silence(1.6)
			SfxSynth.pluck(mix, 0.0, 61.7, 0.8, 1.2, 3.0)
			SfxSynth.swish(mix, 0.0, 0.3, 7500.0, 2500.0, 1.0, 0.3, 0.02)
			for shard: int in 14:
				var freq: float = 1800.0 + float((shard * 787) % 2600)
				SfxSynth.pluck(
					mix, 0.05 + 0.075 * float(shard), freq, 0.3, 0.42 - 0.02 * float(shard)
				)
		&"turn":
			SfxSynth.pluck(mix, 0.0, 440.0, 0.2, 0.6)
			SfxSynth.pluck(mix, 0.09, 659.3, 0.3, 0.6)
			SfxSynth.swish(mix, 0.0, 0.18, 1200.0, 2600.0, 0.4, 0.6, 0.5)
		&"stand":
			# The whole dish draws breath: a low horn, a fifth on top, wind that rises.
			mix = SfxSynth.silence(1.6)
			SfxSynth.pluck(mix, 0.0, 73.4, 1.4, 1.2, 1.2)
			SfxSynth.pluck(mix, 0.22, 110.0, 1.2, 0.9, 1.1)
			SfxSynth.pluck(mix, 0.44, 146.8, 1.1, 0.8, 1.05)
			SfxSynth.swish(mix, 0.0, 1.4, 240.0, 3200.0, 0.8, 0.6, 0.75)
		&"heart":
			mix = SfxSynth.silence(0.34)
			SfxSynth.pluck(mix, 0.0, 55.0, 0.16, 1.2, 2.2)
			SfxSynth.pluck(mix, 0.15, 49.0, 0.18, 0.9, 2.0)
		&"shift":
			# A relay falls and a motor winds up.
			mix = SfxSynth.silence(0.8)
			SfxSynth.swish(mix, 0.0, 0.04, 2600.0, 900.0, 1.0, 0.4)
			SfxSynth.pluck(mix, 0.02, 164.8, 0.7, 0.8, 0.7)
			SfxSynth.swish(mix, 0.05, 0.7, 300.0, 1400.0, 0.6, 0.8, 0.8)
	return mix


## Sounds that can come many times a second: short and dry.
static func _small(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(0.1)
	match sound:
		&"nutrient":
			# A wet gulp with a clear note on top; RunFx climbs a scale with it.
			mix = SfxSynth.silence(0.34)
			SfxSynth.pluck(mix, 0.0, 523.25, 0.32, 0.8, 1.35)
			SfxSynth.pluck(mix, 0.012, 1046.5, 0.16, 0.22)
			SfxSynth.pluck(mix, 0.0, 130.8, 0.12, 0.5, 2.0)
			SfxSynth.swish(mix, 0.0, 0.07, 900.0, 2600.0, 0.4, 0.6, 0.3)
		&"land":
			mix = SfxSynth.silence(0.16)
			SfxSynth.pluck(mix, 0.0, 392.0, 0.15, 0.7, 0.7)
			SfxSynth.swish(mix, 0.0, 0.05, 1500.0, 500.0, 0.4)
		&"bite":
			mix = SfxSynth.silence(0.1)
			SfxSynth.swish(mix, 0.0, 0.04, 700.0, 300.0, 1.0, 0.7)
			SfxSynth.swish(mix, 0.045, 0.05, 900.0, 260.0, 0.9, 0.7, 0.1, 5)
		&"fizz":
			mix = SfxSynth.silence(0.24)
			SfxSynth.swish(mix, 0.0, 0.23, 5200.0, 1800.0, 1.0, 0.3, 0.05)
		&"zap":
			mix = SfxSynth.silence(0.18)
			SfxSynth.pluck(mix, 0.0, 1318.5, 0.16, 0.6, 0.5)
			SfxSynth.swish(mix, 0.0, 0.1, 1200.0, 5200.0, 0.8, 0.7, 0.5)
		&"bloom":
			mix = SfxSynth.silence(0.7)
			for note: int in 4:
				var freq: float = [659.3, 830.6, 987.8, 1318.5][note]
				SfxSynth.pluck(mix, 0.06 * float(note), freq, 0.45, 0.5)
		&"tick":
			SfxSynth.pluck(mix, 0.0, 988.0, 0.05, 0.7)
			SfxSynth.pluck(mix, 0.0, 196.0, 0.08, 0.6, 1.6)
		&"count":
			SfxSynth.pluck(mix, 0.0, 740.0, 0.05, 0.7)
	return mix


## What the player does: drop, cut, the surge after a good cut, burst.
static func _verbs(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(0.5)
	match sound:
		&"drop":
			SfxSynth.pluck(mix, 0.0, 98.0, 0.45, 1.0, 2.6)
			SfxSynth.pluck(mix, 0.03, 392.0, 0.3, 0.3, 1.5)
			SfxSynth.swish(mix, 0.0, 0.2, 2400.0, 300.0, 0.5, 0.5, 0.05)
		&"cut":
			# Two blades: a bright snip, then the softer snap of the stem.
			mix = SfxSynth.silence(0.17)
			SfxSynth.swish(mix, 0.0, 0.035, 6200.0, 3600.0, 1.0, 0.75, 0.1)
			SfxSynth.swish(mix, 0.05, 0.05, 4200.0, 1500.0, 0.9, 0.7, 0.05, 23)
			SfxSynth.pluck(mix, 0.052, 220.0, 0.1, 0.6, 1.8)
		&"surge":
			# Sap rising: a swelling rush under three climbing notes.
			mix = SfxSynth.silence(0.85)
			SfxSynth.swish(mix, 0.0, 0.8, 260.0, 1900.0, 0.8, 0.65, 0.6)
			SfxSynth.pluck(mix, 0.02, 196.0, 0.5, 0.6)
			SfxSynth.pluck(mix, 0.12, 293.7, 0.5, 0.55)
			SfxSynth.pluck(mix, 0.22, 392.0, 0.6, 0.6)
		&"burst":
			# A pop, then a whoosh that opens up and thins out as the spores fly.
			mix = SfxSynth.silence(0.75)
			SfxSynth.pluck(mix, 0.0, 70.0, 0.3, 1.2, 3.0)
			SfxSynth.swish(mix, 0.0, 0.04, 2500.0, 900.0, 0.9, 0.3, 0.05)
			SfxSynth.swish(mix, 0.02, 0.7, 420.0, 3400.0, 1.0, 0.45, 0.25, 41)
	return mix


## Big moments and the clock.
static func _moments(sound: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = SfxSynth.silence(1.0)
	match sound:
		&"colony":
			SfxSynth.pluck(mix, 0.0, 58.0, 0.9, 1.2, 4.0)
			SfxSynth.swish(mix, 0.0, 0.8, 1800.0, 160.0, 1.0, 0.6, 0.05)
			SfxSynth.pluck(mix, 0.1, 349.2, 0.6, 0.3, 1.2)
			SfxSynth.pluck(mix, 0.18, 523.3, 0.7, 0.35)
		&"warning":
			mix = SfxSynth.silence(0.5)
			SfxSynth.pluck(mix, 0.0, 880.0, 0.2, 0.6)
			SfxSynth.pluck(mix, 0.16, 932.3, 0.3, 0.6)
			SfxSynth.swish(mix, 0.0, 0.48, 2500.0, 5200.0, 0.3, 0.85, 0.8)
		&"flash":
			SfxSynth.swish(mix, 0.0, 0.9, 5800.0, 400.0, 1.0, 0.2, 0.02)
			SfxSynth.pluck(mix, 0.0, 82.4, 0.5, 0.8, 3.0)
		&"time_up":
			mix = SfxSynth.silence(0.9)
			SfxSynth.pluck(mix, 0.0, 392.0, 0.6, 0.6)
			SfxSynth.pluck(mix, 0.14, 293.7, 0.6, 0.6)
			SfxSynth.pluck(mix, 0.28, 196.0, 0.6, 0.8)
		&"buy":
			mix = SfxSynth.silence(0.6)
			SfxSynth.pluck(mix, 0.0, 523.25, 0.4, 0.5)
			SfxSynth.pluck(mix, 0.05, 659.25, 0.4, 0.5)
			SfxSynth.pluck(mix, 0.1, 783.99, 0.48, 0.6)
			SfxSynth.swish(mix, 0.0, 0.2, 700.0, 3000.0, 0.35, 0.6, 0.5)
		&"takeover":
			mix = SfxSynth.silence(3.6)
			SfxSynth.pluck(mix, 0.0, 49.0, 1.6, 1.2, 3.0)
			SfxSynth.swish(mix, 0.0, 3.4, 180.0, 2800.0, 0.7, 0.55, 0.6)
			var notes: PackedFloat32Array = [130.8, 196.0, 261.6, 329.6, 392.0, 523.3, 659.3, 784.0]
			for note: int in notes.size():
				SfxSynth.pluck(mix, 0.16 * float(note), notes[note], 2.2, 0.42)
	return mix
