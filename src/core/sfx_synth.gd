class_name SfxSynth
extends RefCounted
## Procedural sounds: every effect and the ambient loop are generated in code, the game
## ships no audio files.

const MIX_RATE: int = 44100


## One enveloped tone that can glide from freq_start to freq_end. 16 bit mono.
static func tone(
	freq_start: float,
	freq_end: float,
	duration: float,
	volume: float = 0.4,
	noise_mix: float = 0.0,
	seed_value: int = 7
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = 0.0
	var attack: float = minf(0.004 * float(MIX_RATE), float(frames) * 0.2)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var freq: float = lerpf(freq_start, freq_end, progress)
		phase += TAU * freq / float(MIX_RATE)
		var envelope: float = minf(float(frame) / maxf(attack, 1.0), 1.0) * pow(1.0 - progress, 2.2)
		var value: float = sin(phase) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		var sample: int = int(clampf(value * envelope * volume, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(frame * 2, sample)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


static func hover() -> AudioStreamWAV:
	return tone(880.0, 990.0, 0.035, 0.16)


static func click() -> AudioStreamWAV:
	return tone(660.0, 440.0, 0.07, 0.32)


static func confirm() -> AudioStreamWAV:
	return tone(520.0, 1040.0, 0.14, 0.3)


static func back() -> AudioStreamWAV:
	return tone(440.0, 260.0, 0.11, 0.3)


static func error() -> AudioStreamWAV:
	return tone(180.0, 120.0, 0.18, 0.34, 0.25)


## Several sine partials with one envelope. For rewards and big moments.
static func chord(
	freqs: PackedFloat32Array, duration: float, volume: float = 0.3, rise: float = 0.0
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var phases: PackedFloat32Array = PackedFloat32Array()
	phases.resize(freqs.size())
	var attack: float = maxf(rise * float(MIX_RATE), 80.0)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var envelope: float = minf(float(frame) / attack, 1.0) * pow(1.0 - progress, 1.6)
		var value: float = 0.0
		for index: int in freqs.size():
			phases[index] += TAU * freqs[index] / float(MIX_RATE)
			value += sin(phases[index])
		value /= float(maxi(freqs.size(), 1))
		bytes.encode_s16(frame * 2, int(clampf(value * envelope * volume, -1.0, 1.0) * 32767.0))
	return _stream(bytes, MIX_RATE)


## Slow dark pad that loops without a click: every partial and every swell fits a whole
## number of times into the loop.
static func ambient_loop(seconds: float = 8.0) -> AudioStreamWAV:
	var rate: int = 22050
	var frames: int = int(seconds * float(rate))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var freqs: PackedFloat32Array = [55.0, 82.5, 110.0, 164.75, 220.0, 329.5]
	var swells: PackedFloat32Array = [1.0, 2.0, 1.0, 3.0, 2.0, 4.0]
	var levels: PackedFloat32Array = [0.5, 0.35, 0.3, 0.16, 0.1, 0.05]
	for frame: int in frames:
		var time: float = float(frame) / float(rate)
		var value: float = 0.0
		for index: int in freqs.size():
			var swell: float = 0.6 + 0.4 * sin(TAU * swells[index] * time / seconds + float(index))
			value += sin(TAU * freqs[index] * time) * levels[index] * swell
		bytes.encode_s16(frame * 2, int(clampf(value * 0.22, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = _stream(bytes, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream


## The named effects of the game, registered by the Audio autoload at start.
static func game_sounds() -> Dictionary[StringName, AudioStream]:
	return {
		&"nutrient": tone(520.0, 800.0, 0.13, 0.34),
		&"drop": tone(320.0, 110.0, 0.28, 0.42),
		&"cut": tone(1900.0, 480.0, 0.08, 0.22, 0.55),
		&"burst": tone(170.0, 55.0, 0.32, 0.46, 0.35),
		&"land": tone(400.0, 640.0, 0.09, 0.24),
		&"fizz": tone(900.0, 300.0, 0.16, 0.18, 0.8),
		&"bite": tone(150.0, 110.0, 0.07, 0.18, 0.5),
		&"colony": tone(240.0, 50.0, 0.7, 0.5, 0.3),
		&"zap": tone(1200.0, 2400.0, 0.1, 0.22, 0.2),
		&"tick": tone(1000.0, 1000.0, 0.04, 0.2),
		&"time_up": tone(440.0, 196.0, 0.5, 0.34),
		&"buy": chord([523.25, 659.25, 783.99], 0.34, 0.32),
		&"count": tone(700.0, 760.0, 0.03, 0.16),
		&"takeover": chord([130.81, 196.0, 261.63, 392.0, 523.25, 783.99], 2.4, 0.5, 0.5),
	}


static func _stream(bytes: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream
