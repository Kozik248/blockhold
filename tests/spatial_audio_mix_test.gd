extends SceneTree
## Godot DSP integration: listener, stereo panning, limiter and pause.
## --headless --audio-driver Dummy --path . --script res://tests/spatial_audio_mix_test.gd

const Manager = preload("res://scripts/system/audio_manager.gd")
var checks := 0
var failures := 0
var audio: Node
var capture: AudioEffectCapture
var capture_slot := -1
var stage: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)


func _wait_wall(seconds: float) -> void:
	var until := Time.get_ticks_usec() + int(seconds * 1_000_000)
	while Time.get_ticks_usec() < until:
		await process_frame


func _hear(seconds: float) -> Vector3:
	# A voice starts in a physics tick and the audio thread mixes in real time. A slow frame can delay
	# both, so the time is counted from the first audible sample.
	var energy := Vector2.ZERO
	var peak := 0.0
	var heard := 0
	var deadline := Time.get_ticks_msec() + 60000
	while heard < int(seconds * AudioServer.get_mix_rate()) and Time.get_ticks_msec() < deadline:
		await process_frame
		for frame in capture.get_buffer(capture.get_frames_available()):
			energy += Vector2(frame.x * frame.x, frame.y * frame.y)
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			if peak > 0.00001:
				heard += 1
	return Vector3(energy.x, energy.y, peak)


func _all_voices_released() -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while audio.active_voice_count() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	return audio.active_voice_count() == 0


func _run() -> void:
	audio = root.get_node("AudioManager")
	stage = Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	root.audio_listener_enable_3d = true
	var bus := AudioServer.get_bus_index(Manager.BUS)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, capture)
	capture_slot = AudioServer.get_bus_effect_count(bus) - 1
	await _wait_wall(0.1)
	# Equal distances and opposite X must shift energy to opposite ears.
	audio.stop_all()
	capture.clear_buffer()
	audio.play_sound_3d(Manager.BUILD_BLOCK, Vector3(-3, 0, -3))
	var left := await _hear(0.5)
	_check(left.z > 0.00001, "3D one-shot reaches the actual audio mix")
	_check(left.x > left.y * 1.1, "source left of camera pans left")
	audio.stop_all()
	capture.clear_buffer()
	audio.play_sound_3d(Manager.BUILD_BLOCK, Vector3(3, 0, -3))
	var right := await _hear(0.5)
	_check(right.y > right.x * 1.1, "source right of camera pans right")
	# Exercise the real limiter with intentionally loud coherent PCM.
	var saved: AudioStream = audio._streams[Manager.MINE_STONE]
	var saved_gain: float = audio.voice_volume_db
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(22050)
	for index in range(pcm.size() / 2):
		pcm.encode_s16(index * 2, int(sin(TAU * 440.0 * index / 22050.0) * 32000.0))
	wave.data = pcm
	audio._streams[Manager.MINE_STONE] = wave
	audio.voice_volume_db = 0.0
	audio.stop_all()
	capture.clear_buffer()
	for index in range(8):
		audio.play_sound_3d(Manager.MINE_STONE, Vector3(0, 0, -0.1))
	var loud := await _hear(0.65)
	_check(loud.z > 0.1 and loud.z <= db_to_linear(-1.0) + 0.001,
		"WorldSFX limiter caps an actual eight-voice hot mix at -1 dB")
	audio._streams[Manager.MINE_STONE] = saved
	audio.voice_volume_db = saved_gain
	# Pause must suspend playback and fallback deadlines, then resume.
	audio.stop_all()
	audio.play_sound_3d(Manager.COLLAPSE_DEBRIS, Vector3(0, 0, -3))
	paused = true
	var remaining: float = 0.0
	for value in audio._remaining:
		remaining += value
	await _wait_wall(0.6)
	_check(audio.active_voice_count() == 1, "pause retains existing voice for longer than its sample duration")
	var after_pause: float = 0.0
	for value in audio._remaining:
		after_pause += value
	_check(is_equal_approx(remaining, after_pause), "paused pool does not consume fallback lifetime")
	paused = false
	_check(await _all_voices_released(), "resume allows the one-shot to finish and release")
	audio.stop_all()
	AudioServer.remove_bus_effect(bus, capture_slot)
	stage.free()
	print("%s: spatial audio DSP (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
