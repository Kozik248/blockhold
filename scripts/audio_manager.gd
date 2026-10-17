extends Node3D
## Autoload: stała pula głosów 3D i krótkie, współdzielone próbki mono.
## W play_sound_3d nie tworzymy węzłów ani próbek; nadmiar pomijamy bez kolejki.

signal sound_played(sound_type: String, position: Vector3, voice: int, pitch: float)

const MINE_STONE := "MINE_STONE"
const CHOP_WOOD := "CHOP_WOOD"
const BUILD_BLOCK := "BUILD_BLOCK"
const COLLAPSE_DEBRIS := "COLLAPSE_DEBRIS"
const UNIT_HIT := "UNIT_HIT"
const EQUIP_ARMOR := "EQUIP_ARMOR"
const BUS := &"WorldSFX"
const WINDOW_USEC := 50_000
const COLLAPSE_LIMIT := 3
const BURST_LIMIT := 8

@export_range(1, 64, 1) var pool_size := 32
@export_range(-40.0, 0.0, 1.0) var voice_volume_db := -18.0
@export_range(1.0, 100.0, 1.0) var unit_size := 16.0
@export_range(10.0, 300.0, 1.0) var max_distance := 120.0
@export var enabled := true
@export_group("Próbki (puste pola używają placeholderów)")
@export var use_placeholders := true
@export var mine_stone: AudioStream
@export var chop_wood: AudioStream
@export var build_block: AudioStream
@export var collapse_debris: AudioStream
@export var unit_hit: AudioStream
@export var equip_armor: AudioStream

var _voices: Array[AudioStreamPlayer3D] = []
var _busy := PackedByteArray()
var _remaining := PackedFloat64Array()
var _last_tick_usec := 0
var _streams: Dictionary = {}
var _burst_times := PackedInt64Array()
var _collapse_times := PackedInt64Array()
var _burst_cursor := 0
var _collapse_cursor := 0
var _voice_cursor := 0
var _rng := RandomNumberGenerator.new()
var metrics := {"played": 0, "limited": 0, "pool_full": 0, "rejected": 0}
var played_counts := {MINE_STONE: 0, CHOP_WOOD: 0, BUILD_BLOCK: 0, COLLAPSE_DEBRIS: 0, UNIT_HIT: 0, EQUIP_ARMOR: 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()
	_prepare_buses()
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null: settings.apply_audio_buses()
	_streams = {MINE_STONE: mine_stone, CHOP_WOOD: chop_wood,
		BUILD_BLOCK: build_block, COLLAPSE_DEBRIS: collapse_debris,
		UNIT_HIT: unit_hit, EQUIP_ARMOR: equip_armor}
	for kind: String in _streams:
		if _streams[kind] == null and use_placeholders:
			_streams[kind] = _make_placeholder(kind)
	pool_size = clampi(pool_size, 1, 64)
	_busy.resize(pool_size)
	_busy.fill(0)
	_remaining.resize(pool_size)
	_remaining.fill(0.0)
	_last_tick_usec = Time.get_ticks_usec()
	_burst_times.resize(BURST_LIMIT)
	_collapse_times.resize(COLLAPSE_LIMIT)
	_reset_windows()
	for index in range(pool_size):
		var voice := AudioStreamPlayer3D.new()
		voice.name = "SpatialVoice%d" % index
		voice.bus = BUS
		voice.max_polyphony = 1
		voice.volume_db = voice_volume_db
		voice.max_db = 0.0 # Nie wzmacniamy bliskiego źródła ponad jego poziom.
		voice.unit_size = unit_size
		voice.max_distance = max_distance
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.attenuation_filter_cutoff_hz = 12000.0
		voice.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(voice)
		voice.finished.connect(_release_voice.bind(index))
		_voices.append(voice)


func play_sound_3d(sound_type: String, position: Vector3) -> bool:
	# Zdarzenia są wywoływane na głównym wątku, nigdy w callbacku solvera
	# ani WorkerThreadPool. Pauza blokuje nowe emisje i pauzuje istniejące.
	if not enabled or not is_inside_tree() or get_tree().paused or not position.is_finite() \
			or not _streams.has(sound_type) or _streams[sound_type] == null:
		metrics.rejected += 1
		return false
	var now := Time.get_ticks_usec()
	# Okno przesuwne, a nie licznik klatki: ten sam limit przy 30/60/144 FPS.
	if _window_full(_burst_times, now) or (sound_type == COLLAPSE_DEBRIS and _window_full(_collapse_times, now)):
		metrics.limited += 1
		return false
	var slot := -1
	for offset in range(_voices.size()):
		var candidate := (_voice_cursor + offset) % _voices.size()
		if _busy[candidate] == 0:
			slot = candidate
			break
	if slot < 0:
		metrics.pool_full += 1
		return false # Nie urywamy trwającego efektu i nie odkładamy go na później.
	var voice := _voices[slot]
	_busy[slot] = 1
	_voice_cursor = (slot + 1) % _voices.size()
	_burst_times[_burst_cursor] = now
	_burst_cursor = (_burst_cursor + 1) % BURST_LIMIT
	if sound_type == COLLAPSE_DEBRIS:
		_collapse_times[_collapse_cursor] = now
		_collapse_cursor = (_collapse_cursor + 1) % COLLAPSE_LIMIT
	voice.global_position = position
	voice.stream = _streams[sound_type]
	voice.pitch_scale = _rng.randf_range(0.9, 1.1)
	_remaining[slot] = voice.stream.get_length() / voice.pitch_scale + 0.1
	voice.volume_db = voice_volume_db
	voice.play()
	metrics.played += 1
	played_counts[sound_type] += 1
	sound_played.emit(sound_type, position, slot, voice.pitch_scale)
	return true


func _window_full(stamps: PackedInt64Array, now: int) -> bool:
	for stamp in stamps:
		if now - stamp >= WINDOW_USEC:
			return false
	return true


func _release_voice(index: int) -> void:
	_busy[index] = 0
	_remaining[index] = 0.0
	_voices[index].stream = null


func _process(_delta: float) -> void:
	# finished bywa opóźniony bez listenera lub poza zasięgiem. Stała pętla
	# 32 slotów odzyskuje takie głosy, bez Timerów i alokacji na pojedynczy efekt.
	var now := Time.get_ticks_usec()
	var elapsed := float(now - _last_tick_usec) / 1_000_000.0
	_last_tick_usec = now
	for index in range(_voices.size()):
		if _busy[index] == 0:
			continue
		_remaining[index] -= elapsed
		if _remaining[index] <= 0.0:
			_voices[index].stop()
			_release_voice(index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		_last_tick_usec = Time.get_ticks_usec() # Pauza nie zużywa pozostałego czasu.


func active_voice_count() -> int:
	var count := 0
	for busy in _busy:
		count += busy
	return count


func stop_all() -> void:
	# Restart/odczyt nie wznawia starych uderzeń po zdjęciu pauzy.
	for voice in _voices:
		voice.stop()
		voice.stream = null
	_busy.fill(0)
	_remaining.fill(0.0)
	_reset_windows()


func _reset_windows() -> void:
	_burst_times.fill(-WINDOW_USEC)
	_collapse_times.fill(-WINDOW_USEC)
	_burst_cursor = 0
	_collapse_cursor = 0


func _prepare_buses() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, &"Master")
		AudioServer.set_bus_volume_db(bus, -3.0)
	_ensure_limiter(bus, -1.0)
	_ensure_limiter(AudioServer.get_bus_index(&"Master"), -0.3)


func _ensure_limiter(bus: int, ceiling: float) -> void:
	for index in range(AudioServer.get_bus_effect_count(bus)):
		if AudioServer.get_bus_effect(bus, index) is AudioEffectHardLimiter:
			return # Nie dublujemy efektu, także w testach wielu instancji.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = ceiling
	limiter.release = 0.1
	AudioServer.add_bus_effect(bus, limiter)


func _make_placeholder(kind: String) -> AudioStreamWAV:
	# Jednorazowa synteza PCM podczas ładowania. Odtwarzanie nie generuje próbek.
	# To krótkie perkusyjne przybliżenia, które można podmienić na mono .ogg/.wav.
	const RATE := 22050
	var seconds := 0.18
	var frequency := 1200.0
	var noise_mix := 0.65
	match kind:
		CHOP_WOOD:
			seconds = 0.20
			frequency = 190.0
			noise_mix = 0.4
		BUILD_BLOCK:
			seconds = 0.16
			frequency = 700.0
			noise_mix = 0.25
		UNIT_HIT:
			seconds = 0.14
			frequency = 145.0
			noise_mix = 0.55
		EQUIP_ARMOR:
			seconds = 0.24
			frequency = 1700.0
			noise_mix = 0.2
		COLLAPSE_DEBRIS:
			seconds = 0.42
			frequency = 70.0
			noise_mix = 0.8
	var samples := int(seconds * RATE)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 4031 + int(frequency)
	var filtered := 0.0
	for index in range(samples):
		var t := float(index) / RATE
		var envelope := minf(1.0, t / 0.003) * pow(1.0 - t / seconds, 2.0)
		filtered = lerpf(filtered, noise.randf_range(-1.0, 1.0), 0.6 if frequency > 500.0 else 0.18)
		var tone := sin(TAU * frequency * t) * exp(-t * 24.0)
		var value := (filtered * noise_mix + tone * (1.0 - noise_mix)) * envelope * 0.65
		pcm.encode_s16(index * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream
