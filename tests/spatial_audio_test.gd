extends SceneTree
## --headless --path . --script res://tests/spatial_audio_test.gd
## Próby limitów używają prawdziwego czasu; integracja korzysta ze scen gry.

const Manager = preload("res://scripts/system/audio_manager.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
var checks := 0
var failures := 0
var finished := false
var audio: Node
var events: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)


func _record(kind: String, position: Vector3, voice: int, pitch: float) -> void:
	events.append({"kind": kind, "position": position, "voice": voice, "pitch": pitch})


func _reset() -> void:
	audio.stop_all()
	events.clear()


func _wait_wall(seconds: float) -> void:
	# Godot może zaliczyć nowemu SceneTreeTimer długi delta klatki importu.
	# Limiter jest oparty na rzeczywistym zegarze, więc badamy ten sam zegar.
	var until := Time.get_ticks_usec() + int(seconds * 1_000_000)
	while Time.get_ticks_usec() < until:
		await process_frame


func _wait_physics(seconds: float) -> void:
	# WORKING Tween używa ticków fizyki; długa klatka ładowania nie może
	# zaliczyć testowi nieodbytych kroków (max_physics_steps_per_frame=3).
	for _tick in range(int(ceil(seconds * Engine.physics_ticks_per_second))):
		await physics_frame
	await process_frame


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not finished:
		printerr("FAIL: spatial audio test timed out")
		quit(1)


func _run() -> void:
	_watchdog()
	audio = root.get_node("AudioManager")
	audio.sound_played.connect(_record)
	_test_library_and_buses()
	await _test_burst_and_pool()
	_test_rejections()
	await _test_worker_strokes()
	_test_commits_and_collapse()
	await _test_completion()
	finished = true
	print("%s: spatial audio (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_library_and_buses() -> void:
	_check(audio._voices.size() == 32 and audio.get_child_count() == 32,
		"autoload prewarms exactly 32 AudioStreamPlayer3D nodes")
	var silent := true
	var spatial := true
	for player: AudioStreamPlayer3D in audio._voices:
		silent = silent and not player.playing and player.stream == null
		spatial = spatial and player.max_polyphony == 1 and player.bus == Manager.BUS \
			and player.max_distance > 0 and player.unit_size > 0 and player.volume_db <= -18.0
	_check(silent and audio.active_voice_count() == 0, "prewarm does not play any audio")
	_check(spatial, "all fixed voices use attenuation, bounded polyphony and conservative gain")
	var streams: Array = []
	for kind: String in audio._streams:
		var stream := audio._streams[kind] as AudioStreamWAV
		_check(stream != null and stream.get_length() > 0 and not stream.stereo \
			and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "finite mono placeholder: " + kind)
		var peak := 0
		for index in range(0, stream.data.size(), 2):
			peak = maxi(peak, absi(stream.data.decode_s16(index)))
		_check(peak > 0 and peak < 32767, "placeholder has audible data and PCM headroom: " + kind)
		streams.append(stream.data)
	_check(streams[0] != streams[1] and streams[0] != streams[2] and streams[0] != streams[3],
		"four action categories have distinct waveforms")
	for bus_name: StringName in [Manager.BUS, &"Master"]:
		var bus := AudioServer.get_bus_index(bus_name)
		var protected := false
		for slot in range(AudioServer.get_bus_effect_count(bus)):
			var effect := AudioServer.get_bus_effect(bus, slot) as AudioEffectHardLimiter
			protected = protected or (effect != null and effect.ceiling_db < 0.0)
		_check(protected, "ceiling limiter protects " + String(bus_name))


func _test_burst_and_pool() -> void:
	_reset()
	var children := audio.get_child_count()
	var successes := 0
	var limited := false
	# The limiter uses the real clock. A burst that the system interrupts for longer than its 50 ms
	# window proves nothing, so it is repeated.
	for attempt in range(100):
		_reset()
		successes = 0
		var started := Time.get_ticks_usec()
		for index in range(50):
			if audio.play_sound_3d(Manager.COLLAPSE_DEBRIS, Vector3(index, 7, 3)):
				successes += 1
		limited = not audio.play_sound_3d(Manager.COLLAPSE_DEBRIS, Vector3.ZERO)
		if Time.get_ticks_usec() - started < Manager.WINDOW_USEC:
			break
	_check(successes == 3 and events.size() == 3 and audio.active_voice_count() == 3,
		"50 simultaneous falling blocks admit only three effects")
	_check(audio.get_child_count() == children, "collapse creates no additional players")
	_check(events[0].position == Vector3(0, 7, 3) and events[2].position == Vector3(2, 7, 3),
		"accepted voices stay at their exact global event positions")
	_check(limited, "another event in the same rolling window remains limited")
	await _wait_wall(0.065)
	_check(audio.play_sound_3d(Manager.COLLAPSE_DEBRIS, Vector3.ZERO),
		"collapse budget replenishes after 50 ms without relying on FPS")
	for attempt in range(100):
		_reset()
		var started := Time.get_ticks_usec()
		for index in range(12):
			audio.play_sound_3d(Manager.MINE_STONE, Vector3(index, 2, 1))
		if Time.get_ticks_usec() - started < Manager.WINDOW_USEC:
			break
	_check(events.size() == 8, "aggregate window also limits a synchronized crowd of workers")
	var range_valid := true
	var pitches: Dictionary = {}
	var voices: Dictionary = {}
	for event in events:
		range_valid = range_valid and event.pitch >= 0.9 and event.pitch <= 1.1
		pitches[event.pitch] = true
		voices[event.voice] = true
	_check(range_valid and pitches.size() > 1, "every accepted strike randomizes pitch within 0.9..1.1")
	_check(voices.size() == 8, "overlapping accepted sounds use distinct pool slots")
	audio.stop_all()
	_check(audio.active_voice_count() == 0, "stop/reset frees all voices synchronously")
	# A tiny independent pool proves exhaustion without waiting for 32 voices.
	var small := Manager.new()
	small.pool_size = 2
	root.add_child(small)
	var count := AudioServer.get_bus_effect_count(AudioServer.get_bus_index(Manager.BUS))
	_check(small.play_sound_3d(Manager.BUILD_BLOCK, Vector3.ZERO) \
		and small.play_sound_3d(Manager.CHOP_WOOD, Vector3.ONE), "two-slot pool accepts two sounds")
	_check(not small.play_sound_3d(Manager.MINE_STONE, Vector3.UP) \
		and small.metrics.pool_full == 1 and small.active_voice_count() == 2,
		"exhaustion drops cosmetics instead of interrupting existing voices")
	_check(small.get_child_count() == 2 and count == 1, "extra manager neither grows pool nor duplicates limiter")
	small.stop_all()
	_check(small.play_sound_3d(Manager.MINE_STONE, Vector3.UP), "reset immediately permits pool reuse")
	small.free()
	_reset()


func _test_rejections() -> void:
	_check(not audio.play_sound_3d("NOT_A_SOUND", Vector3.ZERO), "unknown category is rejected safely")
	_check(not audio.play_sound_3d(Manager.MINE_STONE, Vector3(NAN, 0, 0)), "non-finite position is rejected")
	audio.enabled = false
	_check(not audio.play_sound_3d(Manager.MINE_STONE, Vector3.ZERO), "disabled manager emits nothing")
	audio.enabled = true
	paused = true
	_check(not audio.play_sound_3d(Manager.MINE_STONE, Vector3.ZERO), "pause rejects new action sounds")
	paused = false
	_check(audio.active_voice_count() == 0 and events.is_empty(), "rejections leave pool and budgets untouched")
	var silent := Manager.new()
	silent.use_placeholders = false
	root.add_child(silent)
	_check(not silent.play_sound_3d(Manager.MINE_STONE, Vector3.ZERO), "missing optional asset never starts an empty voice")
	silent.free()


func _test_worker_strokes() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.position = Vector3(27, 3, -16)
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.is_moving = false
	worker.current_task = {"id": -1, "type": TaskManager.TaskType.MINE, "target_cell": Vector3i(6, 1, 5)}
	_reset()
	worker.state = WorkerAI.State.WORKING
	await _wait_physics(0.32)
	_check(events.size() == 1 and events[0].kind == Manager.MINE_STONE,
		"first mining sound occurs at the physical work Tween strike")
	if not events.is_empty():
		_check(events[0].position.is_equal_approx(world.to_global(Vector3(6.5, 1.5, 5.5))),
			"work sound follows target voxel in a translated world")
	await _wait_physics(0.5)
	_check(events.size() == 2, "loop produces one strike per half-second instead of per physics tick")
	worker.abort_task("audio test interrupt")
	var stopped_count := events.size()
	await _wait_physics(0.6)
	_check(events.size() == stopped_count and worker.state != WorkerAI.State.WORKING,
		"task interruption immediately stops future strikes")
	_reset()
	worker.current_task = {"id": -1, "type": TaskManager.TaskType.CHOP_TREE, "target_cell": Vector3i(7, 1, 5)}
	worker.state = WorkerAI.State.WORKING
	await _wait_physics(0.32)
	_check(events.size() == 1 and events[0].kind == Manager.CHOP_WOOD, "chopping selects wood instead of stone")
	worker.state = WorkerAI.State.IDLE
	_reset()
	worker.current_task = {"id": -1, "type": TaskManager.TaskType.BUILD, "target_cell": Vector3i(7, 1, 5)}
	worker.state = WorkerAI.State.WORKING
	await _wait_physics(0.32)
	_check(events.is_empty(), "construction Tween does not play a premature success sound")
	worker.state = WorkerAI.State.IDLE
	worker.current_task = {}
	world.audio_feedback_enabled = false
	_check(not world.play_world_sound(Manager.CHOP_WOOD, Vector3.ZERO), "world audio can be disabled independently of VFX")
	scene.free()
	_reset()


func _test_commits_and_collapse() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.position = Vector3(13, 4, 21)
	var target := Vector3i(7, 1, 7)
	_reset()
	_check(world.place_blueprint(target), "supported building fixture accepts blueprint")
	_check(events.is_empty(), "placing a blueprint does not play build success")
	_check(not world.commit_build(target, C.BlockType.ORE) and events.is_empty(), "wrong payment is silent")
	_check(world.commit_build(target, C.BlockType.STONE), "correct payment commits structure")
	_check(events.size() == 1 and events[0].kind == Manager.BUILD_BLOCK \
		and events[0].position.is_equal_approx(world.to_global(Vector3(target) + Vector3.ONE * 0.5)),
		"successful atomic commit plays once at constructed block")
	world.commit_build(target, C.BlockType.STONE)
	_check(events.size() == 1, "duplicate commit cannot replay success")
	_reset()
	world.debris_per_wave = 50
	for index in range(50):
		var cell := Vector3i(2 + index % 10, 8, 2 + index / 10)
		world.pending_voxels[Integrity.index_of(cell)] = C.BlockType.STONE
		world._pending.append(cell)
	var started := Time.get_ticks_usec()
	world._spawn_wave()
	# Three sounds per 50 ms: exactly three, unless this computer needs longer for the whole wave.
	var windows := 1 + int((Time.get_ticks_usec() - started) / Manager.WINDOW_USEC)
	var wave_sounds := events.size()
	_check(wave_sounds >= 3 and wave_sounds <= 3 * windows and events[0].kind == Manager.COLLAPSE_DEBRIS,
		"real 50-voxel collapse observes sound limiter even with VFX disabled")
	_check(world._pending.is_empty() and world.get_debris_pool().active_count() + world.get_debris_pool().pending_count() == 50,
		"audio limit never discards physical salvage")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "audio-enabled world still roundtrips save state")
	_check(audio.active_voice_count() == 0 and events.size() == wave_sounds,
		"load stops previous sounds and emits no reconstruction audio")
	world.play_world_sound(Manager.BUILD_BLOCK, Vector3.ZERO)
	scene.free()
	_check(audio.active_voice_count() == 0, "leaving a world stops its old audio")
	_reset()


func _test_completion() -> void:
	_reset()
	_check(audio.play_sound_3d(Manager.BUILD_BLOCK, Vector3.ZERO), "finite placeholder starts")
	var deadline := Time.get_ticks_msec() + 60000
	while audio.active_voice_count() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(audio.active_voice_count() == 0, "finite short voice returns to pool even without camera")
	_check(audio.get_child_count() == 32, "all integration tests retain original pool capacity")
