extends SceneTree
const Music = preload("res://scripts/system/music_director.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Settings = preload("res://scripts/system/settings_manager.gd")
var checks := 0
var failures := 0
var music: Node
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _run() -> void:
	music = root.get_node("MusicDirector")
	music.automatic = false
	music.set_process(false)
	music.stop_immediately()
	_check(music.players.size() == 2 and music.get_child_count() == 2,"music owns exactly two fixed non-spatial players")
	_check(root.get_node("AudioManager").get_child_count() == 32,"music does not consume or extend the spatial SFX pool")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
	_check(manifest.version == 1 and manifest.tracks.size() == 5 and not manifest.reference_audio_used and not manifest.third_party_samples_used,"all tracks have explicit original-score provenance")
	for track: Dictionary in manifest.tracks:
		_check(FileAccess.get_sha256("res://audio/"+track.file) == track.sha256,"PCM hash matches provenance for "+track.name)
		_check(track.peak > 0.1 and track.peak < 0.5 and track.rms > 0.02 and track.rms < 0.2,"audible authored track has PCM headroom "+track.name)
		_check(track.channels == 2 and track.sample_rate == 22050 and track.sample_width == 2,"shared stereo PCM format "+track.name)
		if track.loop: _check(maxf(track.seam_delta[0],track.seam_delta[1]) < 128,"loop seam is bounded below -48dBFS "+track.name)
	var before_starts: int = music.metrics.starts
	_check(music.select_state(Music.State.MENU),"menu state accepted")
	for step in range(8): music._advance(0.25,false)
	_check(is_equal_approx(music.gains[0]+music.gains[1],1.0) and music.players.any(func(voice: AudioStreamPlayer): return voice.playing),"menu fades into one real looping player")
	for index in range(100): music.select_state(Music.State.MENU)
	_check(music.metrics.starts == before_starts+1,"unchanged state does not restart music")
	music.select_state(Music.State.INVASION)
	music._advance(0.25,false)
	var playing_before: Array = [music.players[0].stream,music.players[1].stream]
	music.select_state(Music.State.VICTORY)
	_check([music.players[0].stream,music.players[1].stream] == playing_before and music._pending_state == Music.State.VICTORY,"interrupted fade does not cut an audible voice")
	music._advance(0.25,false)
	_check(music._pending_state == -1 and music.players.any(func(voice: AudioStreamPlayer): return voice.stream == music._tracks[Music.State.VICTORY]),"latest desired state starts only after a voice fades to silence")
	for state: int in [Music.State.SETTLEMENT,Music.State.INVASION,Music.State.MENU,Music.State.VICTORY,Music.State.DEFEAT]:
		_check(music.select_state(state),"state transition accepted %d"%state)
		music._advance(0.1,false)
		_check(music.players.filter(func(voice: AudioStreamPlayer): return voice.playing).size() <= 2 and music.get_child_count() == 2,"interrupted crossfade stays within fixed player budget %d"%state)
	for step in range(8): music._advance(0.25,false)
	_check(music.players.filter(func(voice: AudioStreamPlayer): return voice.playing).size() == 1,"obsolete voice stops after fade")
	var old_gains: Array = music.gains.duplicate()
	for bad: float in [0.0,-1.0,NAN,INF]: music._advance(bad,false)
	_check(music.gains == old_gains,"invalid elapsed time cannot corrupt fade gains")
	_check(not music.select_state(-1) and not music.select_state(100) and music.selected == Music.State.DEFEAT,"unknown states cannot alter playback")
	for step in range(3): music._advance(0.25,true)
	_check(is_equal_approx(music.duck,0.35),"pause ducks cosmetic music without mutating simulation")
	for step in range(3): music._advance(0.25,false)
	_check(is_equal_approx(music.duck,1.0),"resume restores music gain")
	music.select_state(Music.State.SILENT)
	for step in range(8): music._advance(0.25,false)
	_check(music.players.all(func(voice: AudioStreamPlayer): return not voice.playing and voice.stream == null),"unsupported/loading state releases both playback streams after fade")
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	_check(music.state_for_scene(menu) == Music.State.MENU,"real packed menu scene selects its theme")
	menu.free()
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(music.state_for_scene(null) == Music.State.SILENT and music.state_for_scene(scene) == Music.State.SILENT,"no active session means silence")
	world.game_session.start(world.ModeRules.Mode.SANDBOX,202617)
	_check(music.state_for_scene(scene) == Music.State.SETTLEMENT,"active sandbox chooses settlement theme")
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.state = GameFlowManager.State.LOADING
	_check(music.state_for_scene(scene) == Music.State.SILENT,"loading a scene does not start settlement music")
	flow.state = GameFlowManager.State.TRANSITIONING
	_check(music.state_for_scene(scene) == Music.State.SILENT,"scene transition requests silence")
	flow.state = GameFlowManager.State.RUNNING
	world.game_session.start(world.ModeRules.Mode.INVASION,202617)
	world.wave_director = world.WaveDirector.new()
	world.wave_director.start()
	_check(music.state_for_scene(scene) == Music.State.SETTLEMENT,"preparation uses settlement theme")
	world.wave_director.phase = world.WaveDirector.Phase.SPAWNING
	_check(music.state_for_scene(scene) == Music.State.INVASION,"spawning invasion chooses active-wave theme")
	world.wave_director.phase = world.WaveDirector.Phase.CLEARING
	_check(music.state_for_scene(scene) == Music.State.INVASION,"unresolved live wave keeps active theme")
	world.wave_director.phase = world.WaveDirector.Phase.INTERMISSION
	_check(music.state_for_scene(scene) == Music.State.SETTLEMENT,"intermission returns settlement theme")
	world.game_session.victory()
	_check(music.state_for_scene(scene) == Music.State.VICTORY,"victory resolves to distinct ending")
	world.game_session.start(world.ModeRules.Mode.INVASION,202617)
	world.game_session.defeat()
	_check(music.state_for_scene(scene) == Music.State.DEFEAT,"defeat resolves to distinct ending")
	var snapshot := world.serialize()
	var next_id: int = world._entity_registry.next_id
	for index in range(20): music.state_for_scene(scene)
	_check(world.serialize() == snapshot and world._entity_registry.next_id == next_id,"music inspection never mutates save state or global IDs")
	scene.free()
	await _settings()
	await _dsp()
	music.select_state(Music.State.MENU)
	for step in range(8): music._advance(0.25,false)
	music.set_process(true)
	paused = true
	await create_timer(0.5).timeout # Counts the same frame time as the fade.
	_check(is_equal_approx(music.duck,0.35) and music.players.any(func(voice: AudioStreamPlayer): return voice.playing),"actual SceneTree pause keeps music playing at ducked gain")
	paused = false
	await create_timer(0.5).timeout
	_check(is_equal_approx(music.duck,1.0),"actual resume restores music without restarting its state")
	music.set_process(false)
	if DisplayServer.get_name() != "headless": await _ui()
	music.stop_immediately()
	print("%s: music director (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
func _settings() -> void:
	var settings := root.get_node("SettingsManager")
	var old_path: String = settings.config_path
	var old: Dictionary = settings.get_settings()
	settings.config_path = "res://.godot/music-settings-test.cfg"
	var legacy := ConfigFile.new()
	legacy.set_value("meta","version",1)
	legacy.set_value("audio","world_sfx_volume",0.25)
	_check(legacy.save(settings.config_path) == OK and settings.load_settings() == OK,"legacy audio config loads")
	_check(settings.get_settings().music_volume == 0.6 and settings.get_settings().world_sfx_volume == 0.25,"music preference defaults without changing legacy SFX")
	for bad: Variant in [true,"0.2",-0.1,1.1,NAN,INF]:
		_check(Settings.normalize_settings({"music_volume":bad}).music_volume == 0.6,"invalid music volume uses independent default")
	var values: Dictionary = settings.get_settings()
	values.music_volume = 0.0
	_check(settings.apply_settings(values) == OK and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"zero music volume persists and mutes only music")
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("WorldSFX")),"music mute leaves spatial effects enabled")
	_check(settings.load_settings() == OK and settings.get_settings().music_volume == 0.0,"music setting survives reload")
	var before: Dictionary = settings.get_settings()
	var gain := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	settings.config_path = "user://missing-music-parent/settings.cfg"
	values.music_volume = 1.0
	_check(settings.apply_settings(values) != OK and settings.get_settings() == before and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) == gain and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"failed persistence preserves active music setting and bus state")
	settings.config_path = old_path
	settings.apply_settings(old,false)
func _dsp() -> void:
	var settings := root.get_node("SettingsManager")
	var old: Dictionary = settings.get_settings()
	var values := old.duplicate(true)
	values.music_volume = 1.0
	values.master_volume = 1.0
	settings.apply_settings(values,false)
	var bus := AudioServer.get_bus_index("Music")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus,capture)
	var slot := AudioServer.get_bus_effect_count(bus)-1
	music.select_state(Music.State.SETTLEMENT)
	for step in range(8): music._advance(0.25,false)
	capture.clear_buffer()
	# The audio thread mixes in real time, so wait for mixed sound rather than for a moment.
	var frames := PackedVector2Array()
	var peak := 0.0
	var deadline := Time.get_ticks_msec()+60000
	while (frames.size() < int(0.3*AudioServer.get_mix_rate()) or peak <= 0.00001) and Time.get_ticks_msec() < deadline:
		await process_frame
		var mixed := capture.get_buffer(capture.get_frames_available())
		for frame: Vector2 in mixed: peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
		frames.append_array(mixed)
	_check(not frames.is_empty() and peak > 0.00001 and peak < 0.5,"authored PCM reaches real stereo Music DSP with headroom")
	var file := FileAccess.open("res://output/music-dsp-"+DisplayServer.get_name()+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"frames":frames.size(),"peak":peak,"bus":"Music","players":music.players.size(),"source":"original_blockhold_offline_score"},"  "))
	file.close()
	music.stop_immediately()
	AudioServer.remove_bus_effect(bus,slot)
	settings.apply_settings(old,false)
func _key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
	await process_frame
func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event,true)
	await process_frame
	await process_frame
func _ui() -> void:
	root.size = Vector2i(1280,800)
	var settings := root.get_node("SettingsManager")
	var old: Dictionary = settings.get_settings()
	var old_path: String = settings.config_path
	settings.config_path = "res://.godot/music-ui.cfg"
	var panel := load("res://scenes/settings_menu.tscn").instantiate() as SettingsMenu
	root.add_child(panel)
	panel.open()
	var slider := panel.get_control(&"music_volume") as HSlider
	var scroll := panel.get_node("Card/Content/Scroll") as ScrollContainer
	scroll.ensure_control_visible(slider)
	for frame in range(4): await process_frame
	slider.grab_focus()
	await _key(KEY_HOME)
	_check(slider.value == 0.0 and panel.has_unsaved_changes() and settings.get_settings().music_volume == old.music_volume,"native music slider edits a draft")
	await _click(panel.get_control(&"apply"))
	_check(settings.get_settings().music_volume == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"native Apply commits independent music mute")
	for scale: float in [0.75,1.0,1.25,1.5]:
		var values: Dictionary = settings.get_settings()
		values.ui_scale = scale
		settings.apply_settings(values,false)
		for frame in range(4): await process_frame
		scroll.ensure_control_visible(slider)
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_node("Card").get_global_rect()) and panel.get_control(&"apply").is_visible_in_tree(),"music controls and actions fit UI scale %s"%scale)
	settings.apply_settings(old,false)
	for frame in range(4): await process_frame
	scroll.ensure_control_visible(slider)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/music-settings.png") == OK,"music settings rendered on real GPU")
	panel.free()
	settings.config_path = old_path
