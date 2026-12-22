class_name SfxSynth
extends RefCounted
## The voices every sound of the game is built from: glided tones, plucks, filtered noise
## and the two looping beds. GameSounds layers them. The game ships no audio files.

const MIX_RATE: int = 44100
const BED_RATE: int = 22050

## One enveloped tone that can glide from freq_start to freq_end. 16 bit mono.
## Which recording of a sound is made: later takes sit a hair off the first one, so a sound
## that comes often never repeats itself exactly. Only GameSounds.takes sets it.
static var take: int = 0


static func tone(
	freq_start: float,
	freq_end: float,
	duration: float,
	volume: float = 0.4,
	noise_mix: float = 0.0,
	seed_value: int = 7
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(frames)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = 0.0
	var attack: float = minf(0.004 * float(MIX_RATE), float(frames) * 0.2)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		phase += TAU * lerpf(freq_start, freq_end, progress) / float(MIX_RATE)
		var envelope: float = minf(float(frame) / maxf(attack, 1.0), 1.0) * pow(1.0 - progress, 2.2)
		var value: float = sin(phase) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		buffer[frame] = value * envelope * volume
	return to_stream(buffer)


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


## An empty buffer of this length for layers to be mixed into.
static func silence(seconds: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(maxi(int(seconds * float(MIX_RATE)), 1))
	return buffer


## Adds a soft plucked voice: a sine with two overtones that die faster than the root.
## bend is the factor the pitch starts at before it settles (1.5 gives a drop of water).
static func pluck(
	buffer: PackedFloat32Array,
	at: float,
	freq: float,
	seconds: float,
	level: float,
	bend: float = 1.0
) -> void:
	var from: int = int(at * float(MIX_RATE))
	var frames: int = mini(int(seconds * float(MIX_RATE)), buffer.size() - from)
	var phase: float = 0.0
	freq *= 1.0 + 0.011 * float(take)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var settle: float = exp(-progress * 14.0)
		phase += TAU * freq * lerpf(1.0, bend, settle) / float(MIX_RATE)
		var fall: float = minf(float(frame) / 130.0, 1.0) * pow(1.0 - progress, 2.6)
		var value: float = sin(phase)
		value += sin(phase * 2.0) * 0.35 * fall + sin(phase * 3.01) * 0.2 * fall * fall
		buffer[from + frame] += value * fall * level


## Adds noise through a band filter whose center glides, the base of every swish, snip and
## squelch. resonance near 0 is airy, near 1 whistles. peak is where the swell is loudest.
static func swish(
	buffer: PackedFloat32Array,
	at: float,
	seconds: float,
	freq_start: float,
	freq_end: float,
	level: float,
	resonance: float = 0.4,
	peak: float = 0.1,
	seed_value: int = 11
) -> void:
	var from: int = int(at * float(MIX_RATE))
	var frames: int = mini(int(seconds * float(MIX_RATE)), buffer.size() - from)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value + take * 101
	freq_start *= 1.0 + 0.07 * float(take)
	freq_end *= 1.0 - 0.05 * float(take)
	var low: float = 0.0
	var band: float = 0.0
	var damping: float = lerpf(1.4, 0.12, resonance)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var freq: float = freq_start * pow(freq_end / freq_start, progress)
		var pace: float = 2.0 * sin(PI * minf(freq, 7000.0) / float(MIX_RATE))
		var high: float = rng.randf_range(-1.0, 1.0) - low - damping * band
		band += pace * high
		low += pace * band
		var swell: float = progress / maxf(peak, 0.001)
		if progress >= peak:
			swell = pow((1.0 - progress) / maxf(1.0 - peak, 0.001), 2.0)
		buffer[from + frame] += band * damping * swell * level


## Scales a buffer so its loudest sample is peak. Layers can then be mixed freely and no
## sound can clip.
static func normalize(buffer: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var loudest: float = 0.0001
	for value: float in buffer:
		loudest = maxf(loudest, absf(value))
	var gain: float = peak / loudest
	var result: PackedFloat32Array = buffer.duplicate()
	for frame: int in result.size():
		result[frame] *= gain
	# A few last samples fade out, so a cut tail never clicks.
	var tail: int = mini(200, result.size())
	for frame: int in tail:
		result[result.size() - 1 - frame] *= float(frame) / float(tail)
	return result


## Several sine partials with one envelope. For rewards and big moments.
static func chord(
	freqs: PackedFloat32Array, duration: float, volume: float = 0.3, rise: float = 0.0
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(frames)
	var attack: float = maxf(rise * float(MIX_RATE), 80.0)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var envelope: float = minf(float(frame) / attack, 1.0) * pow(1.0 - progress, 1.6)
		var value: float = 0.0
		for freq: float in freqs:
			value += sin(TAU * freq * float(frame) / float(MIX_RATE))
		buffer[frame] = value / float(maxi(freqs.size(), 1)) * envelope * volume
	return to_stream(buffer)


## The organic bed under a run: a slow drone that breathes, wet noise that comes and goes
## like something moving in gel, and single drops far away. Every part fits a whole number
## of times into the loop or is written around its end, so the seam cannot be heard.
static func ambient_loop(seconds: float = 12.0) -> AudioStreamWAV:
	var frames: int = int(seconds * float(BED_RATE))
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(frames)
	var freqs: PackedFloat32Array = [55.0, 82.5, 110.0, 130.75, 164.75, 220.0]
	var swells: PackedInt32Array = [1, 2, 1, 3, 2, 3]
	var levels: PackedFloat32Array = [0.5, 0.34, 0.26, 0.12, 0.12, 0.07]
	for frame: int in frames:
		var share: float = float(frame) / float(frames)
		var value: float = 0.0
		for index: int in freqs.size():
			# The nearest pitch that closes the loop.
			var turns: float = roundf(freqs[index] * seconds)
			var swell: float = 0.55 + 0.45 * sin(TAU * float(swells[index]) * share + float(index))
			value += sin(TAU * turns * share) * levels[index] * swell
		buffer[frame] = value
	_add_wet_noise(buffer, 0.5)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	for drop: int in int(seconds * 1.4):
		var notes: PackedFloat32Array = [329.6, 392.0, 440.0, 523.3, 659.3]
		var freq: float = notes[rng.randi_range(0, notes.size() - 1)]
		_add_drop(buffer, rng.randi_range(0, frames - 1), freq, rng.randf_range(0.03, 0.1))
	return _loop(buffer, 0.3)


## A second bed that is faded in as the dish fills up: a fast shimmer an octave higher and
## a heartbeat, so a late run feels crowded.
static func growth_loop(seconds: float = 6.0) -> AudioStreamWAV:
	var frames: int = int(seconds * float(BED_RATE))
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(frames)
	var freqs: PackedFloat32Array = [220.0, 261.63, 329.63, 440.0]
	var beats: int = int(seconds * 2.0)
	for frame: int in frames:
		var share: float = float(frame) / float(frames)
		var value: float = 0.0
		for index: int in freqs.size():
			var gate: float = 0.5 + 0.5 * sin(TAU * float(beats * 2) * share + float(index) * 1.57)
			value += sin(TAU * roundf(freqs[index] * seconds) * share) * 0.16 * gate * gate
		var beat: float = fposmod(share * float(beats), 1.0)
		value += sin(TAU * 48.0 * beat / float(beats) * seconds) * exp(-beat * 9.0) * 0.7
		buffer[frame] = value
	return _loop(buffer, 0.28)


## Writes a buffer into a 16 bit mono stream. Clamps, but nothing should ever need it.
static func to_stream(buffer: PackedFloat32Array, rate: int = MIX_RATE) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(buffer.size() * 2)
	for frame: int in buffer.size():
		bytes.encode_s16(frame * 2, int(clampf(buffer[frame], -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream


## Low filtered noise in three slow breaths, silent at the seam of the loop.
static func _add_wet_noise(buffer: PackedFloat32Array, level: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var low: float = 0.0
	var lower: float = 0.0
	for frame: int in buffer.size():
		var share: float = float(frame) / float(buffer.size())
		var breath: float = pow(sin(PI * fposmod(share * 3.0, 1.0)), 2.0)
		low += (rng.randf_range(-1.0, 1.0) - low) * (0.03 + 0.05 * breath)
		lower += (low - lower) * 0.02
		buffer[frame] += (low - lower) * breath * level


static func _add_drop(buffer: PackedFloat32Array, start: int, freq: float, level: float) -> void:
	var frames: int = mini(int(0.35 * float(BED_RATE)), buffer.size())
	var phase: float = 0.0
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		phase += TAU * freq * (1.0 + 0.5 * exp(-progress * 20.0)) / float(BED_RATE)
		var fall: float = minf(float(frame) / 60.0, 1.0) * pow(1.0 - progress, 3.0)
		buffer[(start + frame) % buffer.size()] += sin(phase) * fall * level


static func _loop(buffer: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var loudest: float = 0.0001
	for value: float in buffer:
		loudest = maxf(loudest, absf(value))
	for frame: int in buffer.size():
		buffer[frame] *= peak / loudest
	var stream: AudioStreamWAV = to_stream(buffer, BED_RATE)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	# The last frame that is played. One more reads past the buffer and crashes Android.
	stream.loop_end = buffer.size() - 1
	return stream
