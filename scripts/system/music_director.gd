extends Node
## Original, offline-rendered music. This cosmetic service never writes simulation state.
enum State { SILENT, MENU, SETTLEMENT, INVASION, VICTORY, DEFEAT }
const Session = preload("res://scripts/system/game_session.gd")
const Waves = preload("res://scripts/combat/wave_director.gd")
const BUS := &"Music"
const FADE_SECONDS := 1.5
const SOURCES := {
	State.MENU:preload("res://audio/menu.wav"),
	State.SETTLEMENT:preload("res://audio/settlement.wav"),
	State.INVASION:preload("res://audio/invasion.wav"),
	State.VICTORY:preload("res://audio/victory.wav"),
	State.DEFEAT:preload("res://audio/defeat.wav")}
static var _tracks: Dictionary = {}
@export var automatic := true
var players: Array[AudioStreamPlayer] = []
var gains: Array[float] = [0.0,0.0]
var targets: Array[float] = [0.0,0.0]
var _pending_state := -1
var selected := State.SILENT
var duck := 1.0
var _poll_age := 0.0
var metrics := {"starts":0,"transitions":0,"polls":0}
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,BUS)
		AudioServer.set_bus_send(bus,&"Master")
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null: settings.apply_audio_buses()
	if _tracks.is_empty():
		for state: int in SOURCES:
			var stream := SOURCES[state].duplicate() as AudioStreamWAV
			if state in [State.MENU,State.SETTLEMENT,State.INVASION]:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_begin = 0
				stream.loop_end = stream.data.size() / (4 if stream.stereo else 2)
			else: stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
			_tracks[state] = stream
	for index in range(2):
		var voice := AudioStreamPlayer.new()
		voice.name = "MusicVoice%d"%index
		voice.bus = BUS
		voice.max_polyphony = 1
		voice.volume_db = -80.0
		add_child(voice)
		players.append(voice)
func state_for_scene(scene: Node) -> int:
	if not is_instance_valid(scene): return State.SILENT
	if scene.scene_file_path == "res://scenes/main_menu.tscn": return State.MENU
	var world := scene.get_node_or_null("VoxelWorldManager") as VoxelWorldManager
	if world == null or world.is_world_generating() or not world.game_session.active: return State.SILENT
	var flow := scene.get_node_or_null("GameFlowManager") as GameFlowManager
	if flow != null and flow.state in [GameFlowManager.State.LOADING,GameFlowManager.State.TRANSITIONING]: return State.SILENT
	if world.game_session.status == Session.Status.VICTORY: return State.VICTORY
	if world.game_session.status == Session.Status.DEFEAT: return State.DEFEAT
	if world.wave_director != null and world.wave_director.phase in [Waves.Phase.SPAWNING,Waves.Phase.CLEARING]: return State.INVASION
	return State.SETTLEMENT
func select_state(value: int) -> bool:
	if value < State.SILENT or value > State.DEFEAT: return false
	if value == selected: return true
	selected = value as State
	_pending_state = -1
	metrics.transitions += 1
	if value == State.SILENT:
		targets = [0.0,0.0]
		return true
	_start_state(value)
	return true
func _start_state(value: int) -> void:
	var slot := -1
	for index in range(2):
		if players[index].stream == _tracks[value] and players[index].playing:
			slot = index
			break
	if slot < 0:
		slot = 0 if gains[0] <= gains[1] else 1
		if gains[slot] > 0.0001:
			# Retire the quieter voice before reusing it; retain only latest desire.
			_pending_state = value
			targets[slot] = 0.0
			targets[1-slot] = 1.0
			return
		players[slot].stop()
		players[slot].stream = _tracks[value]
		players[slot].volume_db = -80.0
		players[slot].play()
		gains[slot] = 0.0
		metrics.starts += 1
	targets = [0.0,0.0]
	targets[slot] = 1.0
func _advance(delta: float, paused: bool) -> void:
	if not is_finite(delta) or delta <= 0.0: return
	var step := minf(delta,0.25)
	duck = move_toward(duck,0.35 if paused else 1.0,step/0.35)
	for index in range(2):
		gains[index] = move_toward(gains[index],targets[index],step/FADE_SECONDS)
		players[index].volume_db = linear_to_db(maxf(0.0001,gains[index]*duck))
		if gains[index] == 0.0 and targets[index] == 0.0:
			players[index].stop()
			players[index].stream = null
	if _pending_state >= 0 and minf(gains[0],gains[1]) <= 0.0001:
		var desired := _pending_state
		_pending_state = -1
		_start_state(desired)
func _process(delta: float) -> void:
	if automatic:
		_poll_age -= minf(maxf(delta,0.0),0.25)
		if _poll_age <= 0.0:
			_poll_age = 0.2
			metrics.polls += 1
			select_state(state_for_scene(get_tree().current_scene))
	_advance(delta,get_tree().paused)
func stop_immediately() -> void:
	_pending_state = -1
	selected = State.SILENT
	gains = [0.0,0.0]
	targets = [0.0,0.0]
	for voice: AudioStreamPlayer in players:
		voice.stop()
		voice.stream = null
		voice.volume_db = -80.0
