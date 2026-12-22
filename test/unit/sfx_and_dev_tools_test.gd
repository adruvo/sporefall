extends GdUnitTestSuite


func test_tone_has_expected_format_and_length() -> void:
	var stream: AudioStreamWAV = SfxSynth.tone(440.0, 880.0, 0.1)
	assert_int(stream.format).is_equal(AudioStreamWAV.FORMAT_16_BITS)
	assert_int(stream.mix_rate).is_equal(SfxSynth.MIX_RATE)
	assert_bool(stream.stereo).is_false()
	assert_int(stream.data.size()).is_equal(4410 * 2)
	assert_float(stream.get_length()).is_equal_approx(0.1, 0.005)


func test_tone_is_audible_and_ends_silent() -> void:
	var data: PackedByteArray = SfxSynth.tone(440.0, 440.0, 0.1, 0.5).data
	var peak: int = 0
	for frame: int in data.size() / 2:
		peak = maxi(peak, absi(data.decode_s16(frame * 2)))
	assert_int(peak).is_between(3000, 17000)
	assert_int(absi(data.decode_s16(data.size() - 2))).is_less(50)


func test_tone_is_deterministic() -> void:
	var a: PackedByteArray = SfxSynth.tone(200.0, 100.0, 0.05, 0.4, 0.3, 5).data
	var b: PackedByteArray = SfxSynth.tone(200.0, 100.0, 0.05, 0.4, 0.3, 5).data
	assert_bool(a == b).is_true()


func test_presets_exist() -> void:
	var presets: Array[AudioStreamWAV] = [
		SfxSynth.hover(),
		SfxSynth.click(),
		SfxSynth.confirm(),
		SfxSynth.back(),
		SfxSynth.error(),
	]
	for stream: AudioStreamWAV in presets:
		assert_int(stream.data.size()).is_greater(100)


## Loudest sample, mean level and constant offset of a stream, all 0 to 1.
func _measure(stream: AudioStreamWAV) -> Vector3:
	var peak: int = 0
	var squares: float = 0.0
	var sum: float = 0.0
	@warning_ignore("integer_division")
	var frames: int = stream.data.size() / 2
	for frame: int in frames:
		var sample: int = stream.data.decode_s16(frame * 2)
		peak = maxi(peak, absi(sample))
		squares += float(sample) * float(sample)
		sum += float(sample)
	return Vector3(float(peak), sqrt(squares / float(frames)), absf(sum / float(frames))) / 32767.0


func test_every_game_sound_hits_its_level_without_clipping() -> void:
	var sounds: Dictionary[StringName, AudioStream] = GameSounds.build()
	assert_int(sounds.size()).is_equal(GameSounds.PEAKS.size())
	for sound: StringName in sounds:
		var stream: AudioStreamWAV = sounds[sound]
		var level: Vector3 = _measure(stream)
		var note: String = (
			"%s: peak %.3f mean %.3f offset %.4f" % [sound, level.x, level.y, level.z]
		)
		assert_float(level.x).override_failure_message(note).is_less(0.75)
		assert_float(level.x).override_failure_message(note).is_equal_approx(
			GameSounds.PEAKS[sound], 0.03
		)
		# Neither a lone click nor a wall of noise.
		assert_float(level.y / level.x).override_failure_message(note).is_between(0.04, 0.5)
		assert_float(level.z).override_failure_message(note).is_less(0.02)
		assert_float(stream.get_length()).is_between(0.05, 4.0)
		assert_int(absi(stream.data.decode_s16(stream.data.size() - 2))).is_less(60)


func test_frequent_sounds_have_takes_that_differ_and_keep_the_level() -> void:
	var first: Dictionary[StringName, AudioStream] = GameSounds.build()
	var takes: Dictionary[StringName, Array] = GameSounds.takes()
	assert_int(SfxSynth.take).is_equal(0)
	for sound: StringName in GameSounds.FREQUENT:
		assert_int(takes[sound].size()).is_equal(GameSounds.TAKES - 1)
		var main: AudioStreamWAV = first[sound]
		for take: AudioStreamWAV in takes[sound]:
			assert_bool(take.data == main.data).is_false()
			assert_float(_measure(take).x).is_equal_approx(GameSounds.PEAKS[sound], 0.03)


func test_beds_are_quiet_and_loop_without_a_click() -> void:
	for stream: AudioStreamWAV in [SfxSynth.ambient_loop(4.0), SfxSynth.growth_loop(2.0)]:
		var level: Vector3 = _measure(stream)
		assert_float(level.x).is_between(0.2, 0.35)
		assert_float(level.y).is_between(0.02, 0.2)
		assert_float(level.z).is_less(0.02)
		# The step over the seam is no bigger than the biggest step inside the loop.
		var data: PackedByteArray = stream.data
		@warning_ignore("integer_division")
		var frames: int = data.size() / 2
		var biggest: int = 0
		for frame: int in range(1, frames):
			biggest = maxi(
				biggest, absi(data.decode_s16(frame * 2) - data.decode_s16(frame * 2 - 2))
			)
		var seam: int = absi(data.decode_s16(0) - data.decode_s16(data.size() - 2))
		assert_int(seam).is_less_equal(biggest)


func test_eat_chain_climbs_in_pitch() -> void:
	var last: float = 0.0
	for chain: int in range(1, RunFx.CHAIN_NOTES.size() + 1):
		var pitch: float = RunFx.chain_pitch(chain)
		assert_float(pitch).is_greater(last)
		last = pitch
	assert_float(RunFx.chain_pitch(1)).is_equal(1.0)


func test_voices_mix_into_a_buffer() -> void:
	var buffer: PackedFloat32Array = SfxSynth.silence(0.1)
	SfxSynth.pluck(buffer, 0.0, 440.0, 0.1, 3.0)
	SfxSynth.swish(buffer, 0.02, 0.5, 400.0, 4000.0, 3.0)
	var mixed: PackedFloat32Array = SfxSynth.normalize(buffer, 0.5)
	var peak: float = 0.0
	for value: float in mixed:
		peak = maxf(peak, absf(value))
	assert_float(peak).is_equal_approx(0.5, 0.01)
	assert_float(mixed[mixed.size() - 1]).is_equal(0.0)


func test_chord_and_ambient_loop() -> void:
	var chord: AudioStreamWAV = SfxSynth.chord([220.0, 330.0], 0.05)
	assert_int(chord.data.size()).is_greater(100)
	var loop: AudioStreamWAV = SfxSynth.ambient_loop(0.5)
	assert_int(loop.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_int(loop.loop_end).is_equal(loop.data.size() / 2 - 1)


func test_zero_duration_still_gives_a_valid_stream() -> void:
	assert_int(SfxSynth.tone(440.0, 440.0, 0.0).data.size()).is_equal(2)


func test_dev_tools_argument_parsing() -> void:
	var arguments: PackedStringArray = PackedStringArray(["--autoplay=smoke", "--bench", "x"])
	assert_str(DevTools.argument(arguments, "--autoplay")).is_equal("smoke")
	assert_str(DevTools.argument(arguments, "--bench")).is_equal("1")
	assert_str(DevTools.argument(arguments, "--missing")).is_equal("")
	assert_str(DevTools.argument(PackedStringArray(["--autoplayer=1"]), "--autoplay")).is_equal("")


func test_dev_tools_scripts_exist_and_tests_are_not_automated() -> void:
	for flag: String in DevTools.TOOLS:
		assert_bool(ResourceLoader.exists(DevTools.TOOLS[flag])).is_true()
	assert_bool(DevTools.is_automated()).is_false()
	DevTools.force_automated = true
	assert_bool(DevTools.is_automated()).is_true()
	DevTools.force_automated = false
