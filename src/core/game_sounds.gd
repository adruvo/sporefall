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
}


static func build() -> Dictionary[StringName, AudioStream]:
	var sounds: Dictionary[StringName, AudioStream] = {}
	for sound: StringName in PEAKS:
		var buffer: PackedFloat32Array = SfxSynth.normalize(_layers(sound), PEAKS[sound])
		sounds[sound] = SfxSynth.to_stream(buffer)
	return sounds


static func _layers(sound: StringName) -> PackedFloat32Array:
	match sound:
		&"nutrient", &"land", &"bite", &"fizz", &"tick", &"count", &"zap", &"bloom":
			return _small(sound)
		&"cut", &"surge", &"burst", &"drop":
			return _verbs(sound)
	return _moments(sound)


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
