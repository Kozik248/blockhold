extends Node
## Autoload SaveManager. Jedna transakcja na głównym wątku, również w pauzie.
## Plik przechowuje wyłącznie dane Variant, bez Node, Resource i WeakRef.
signal status_changed(message: String)
signal slot_names_changed
var slot_names: Dictionary = {}
const SLOT_NAME_LIMIT := 48

const FORMAT_VERSION := 1
const MAGIC := 0x42485356 # BHSV, wewnątrz kontenera FileAccess ZSTD.
const MAX_BYTES := 64 * 1024 * 1024
const Validator = preload("res://scripts/system/save_state_validator.gd")
const Preview = preload("res://scripts/system/save_preview.gd")
const WaveDirector = preload("res://scripts/combat/wave_director.gd")
@export var save_path := "user://savegame.sav"
var active_slot := 1
var autosave_enabled := true
var _autosave_elapsed := 0.0
var _autosave_world_id := 0
var _autosave_session_time := 0.0
const AUTOSAVE_SECONDS := 300.0
const PREFERENCES := "user://save-preferences.cfg"
var _autosaving := false
var last_error := OK
var last_message := ""
var last_raw_bytes := 0
var last_file_bytes := 0
var _busy := false
var _pending_data: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(PREFERENCES) == OK:
		var slot: Variant = config.get_value("save", "slot", 1)
		var enabled: Variant = config.get_value("save", "autosave", true)
		if slot is int and slot >= 0 and slot <= 3: active_slot = slot
		if enabled is bool: autosave_enabled = enabled
		save_path = slot_path(active_slot)
		for index in range(1,4):
			var label:Variant = config.get_value("names",str(index),"")
			if label is String and _valid_slot_name(label) and not label.strip_edges().is_empty():slot_names[index] = label.strip_edges()


static func slot_path(slot: int) -> String:
	match slot:
		0: return "user://autosave.sav"
		1: return "user://savegame.sav"
		2: return "user://savegame-2.sav"
		3: return "user://savegame-3.sav"
	return ""


func select_slot(slot: int) -> bool:
	if _busy or slot_path(slot).is_empty(): return false
	var previous_slot := active_slot
	var previous_path := save_path
	active_slot = slot
	save_path = slot_path(slot)
	var error := _save_preferences()
	if error != OK:
		active_slot = previous_slot
		save_path = previous_path
		_report(error,"Nie udało się zachować wyboru slotu. Poprzedni slot pozostaje wybrany.")
		return false
	return true


func set_autosave(enabled: bool) -> Error:
	if _busy:return _report(ERR_BUSY,"Zapis jest w toku. Spróbuj zmienić autozapis za chwilę.")
	var previous := autosave_enabled
	autosave_enabled = enabled
	var error := _save_preferences()
	if error != OK:
		autosave_enabled = previous
		return _report(error,"Nie udało się zachować ustawienia autozapisu. Poprzednie ustawienie pozostaje aktywne.")
	_autosave_elapsed = 0.0
	return OK


func _save_preferences() -> Error:
	var config := ConfigFile.new()
	config.set_value("save", "slot", active_slot)
	config.set_value("save", "autosave", autosave_enabled)
	for index in slot_names:config.set_value("names",str(index),slot_names[index])
	# Preserve the previous configuration if writing or promotion fails.
	var temporary := PREFERENCES+".tmp"
	var error := config.save(temporary)
	if error == OK:
		var verified := ConfigFile.new()
		error = verified.load(temporary)
		if error == OK and verified.encode_to_text() != config.encode_to_text():error = ERR_FILE_CORRUPT
	if error == OK:error = DirAccess.rename_absolute(temporary,PREFERENCES)
	if error != OK and FileAccess.file_exists(temporary):DirAccess.remove_absolute(temporary)
	return error


static func _valid_slot_name(value:String) -> bool:
	if value.length() > SLOT_NAME_LIMIT:return false
	for index in range(value.length()):
		if value.unicode_at(index) < 32 or value.unicode_at(index) == 127:return false
	return true


func get_slot_name(slot:int) -> String:
	if slot == 0:return "Autozapis"
	if slot < 1 or slot > 3:return ""
	return slot_names.get(slot,"Slot %d" % slot)


func set_slot_name(slot:int, value:String) -> Error:
	if _busy:return ERR_BUSY
	if slot < 1 or slot > 3 or not _valid_slot_name(value):return ERR_INVALID_PARAMETER
	var previous:Dictionary = slot_names.duplicate()
	var cleaned := value.strip_edges()
	if cleaned.is_empty():slot_names.erase(slot)
	else:slot_names[slot] = cleaned
	var error := _save_preferences()
	if error != OK:
		slot_names = previous
		return _report(error,"Nie udało się zachować nazwy slotu.")
	slot_names_changed.emit()
	return OK


func slot_summary(slot:int) -> Dictionary:
	var path := slot_path(slot)
	var result := {"slot":slot,"name":get_slot_name(slot),"path":path,"exists":false,"backup":false,"error":ERR_INVALID_PARAMETER,"modified_unix":0,"mode":-1,"elapsed_seconds":0.0,"seed":0,"map_layout":"single.v1","preview_png":PackedByteArray()}
	if path.is_empty():return result
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path+".bak"):
		path += ".bak"
		result.backup = true
	result.path = path
	result.exists = FileAccess.file_exists(path)
	if not result.exists:
		result.error = ERR_FILE_NOT_FOUND
		return result
	# The same bounded hash/format/world validation as Load, without selecting a
	# different slot or deserializing actors. Never infer validity from mtime alone.
	var decoded := _read_file(path)
	result.error = decoded.error
	result.modified_unix = FileAccess.get_modified_time(path)
	if decoded.error == OK:
		var png:Variant = decoded.data.get("preview_png")
		if Preview.decode(png) != null:result.preview_png = png.duplicate()
		var state:Dictionary = decoded.data.world
		result.seed = state.get("last_island_seed",0)
		result.map_layout = state.get("map_layout","single.v1")
		if state.has("authored_map"):
			result.authored_map_title = state.authored_map.definition.title
		var session:Dictionary = state.get("game_session",{})
		if not session.is_empty():
			result.mode = session.mode
			result.rule_profile = session.get("rule_profile","standard.v1")
			result.elapsed_seconds = session.elapsed_seconds
		if state.has("wave_director"):
			var director := WaveDirector.new()
			director.restore(state.wave_director)
			result.wave_caption = director.caption()
	return result


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var world := scene.get_node_or_null("VoxelWorldManager") as VoxelWorldManager if scene != null else null
	if world != null: tick_autosave(delta, world)


func tick_autosave(delta: float, world: VoxelWorldManager) -> void:
	if not is_instance_valid(world): return
	if bool(world.get_meta("_blockhold_editor_playtest",false)):
		_autosave_elapsed=0.0
		return
	var session_time := world.game_session.elapsed_seconds
	if _autosave_world_id != world.get_instance_id() or session_time < _autosave_session_time:
		_autosave_elapsed = 0.0
	_autosave_world_id = world.get_instance_id()
	_autosave_session_time = session_time
	if not autosave_enabled:
		_autosave_elapsed = 0.0
		return
	if _busy or not is_finite(delta) or delta <= 0.0 or not is_instance_valid(world) \
			or not world.game_session.active or world.game_session.status != world.GameSession.Status.RUNNING \
			or not world.can_issue_orders() or world.is_world_loading(): return
	_autosave_elapsed += delta
	if _autosave_elapsed < AUTOSAVE_SECONDS: return
	_autosave_elapsed = 0.0
	_autosaving = true
	var error := save_game(world)
	_autosaving = false
	_report(error, "Autozapis wykonany." if error == OK else "Autozapis nie powiódł się; poprzedni plik jest zachowany.")


func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")


func has_pending_load() -> bool:
	return not _pending_data.is_empty()


func clear_pending_load() -> void:
	_pending_data.clear()


func save_game(world: Node, preview_png:PackedByteArray = PackedByteArray()) -> Error:
	if is_instance_valid(world) and bool(world.get_meta("_blockhold_editor_playtest",false)):return _report(ERR_UNAVAILABLE,"Próba mapy nie korzysta z zapisów rozgrywki.")
	if active_slot == 0 and not _autosaving: return _report(ERR_UNAVAILABLE, "Wybierz slot ręczny, aby zapisać grę.")
	if _busy or not is_instance_valid(world) or not world.has_method("serialize"):
		return _report(ERR_BUSY, "Nie można teraz zapisać gry.")
	if not preview_png.is_empty() and Preview.decode(preview_png) == null:
		return _report(ERR_INVALID_DATA,"Nieprawidłowa miniatura zapisu.")
	_busy = true
	var was_paused := get_tree().paused
	get_tree().paused = true
	var state: Dictionary = world.serialize()
	var error: Error = Validator.validate(state)
	if error == OK:
		var checkpoint := {"version":FORMAT_VERSION,"world":state}
		if not preview_png.is_empty():checkpoint.preview_png = preview_png.duplicate()
		error = _write_snapshot(checkpoint,slot_path(0) if _autosaving else save_path)
	get_tree().paused = was_paused
	_busy = false
	return _report(error, "Gra zapisana." if error == OK else "Nie udało się zapisać gry (%d)." % error)


func save_with_preview(world:Node3D) -> Error:
	if _busy or not is_instance_valid(world) or not world.is_inside_tree():return ERR_BUSY
	if active_slot == 0:return ERR_UNAVAILABLE
	var tree := get_tree()
	var scene := tree.current_scene
	var epoch:int = world.get("_command_epoch")
	var was_paused := tree.paused
	_busy = true
	tree.paused = true
	var png:PackedByteArray = await Preview.capture(world)
	_busy = false
	if not is_instance_valid(world) or tree.current_scene != scene or world.get("_command_epoch") != epoch:
		tree.paused = was_paused if tree.current_scene == scene else false
		return _report(ERR_BUSY,"Świat zmienił się podczas przygotowywania zapisu.")
	var error := save_game(world,png)
	var flow := world.get_node_or_null("../GameFlowManager")
	tree.paused = was_paused or (flow != null and flow.get("state") == GameFlowManager.State.GAME_OVER)
	return error


func load_game(world: Node) -> Error:
	if is_instance_valid(world) and bool(world.get_meta("_blockhold_editor_playtest",false)):return _report(ERR_UNAVAILABLE,"Próba mapy nie korzysta z zapisów rozgrywki.")
	if _busy or not is_instance_valid(world) or not world.has_method("deserialize"):
		return _report(ERR_BUSY, "Nie można teraz wczytać gry.")
	var result := read_save()
	if result.error != OK:
		return _report(result.error, "Zapis jest niedostępny lub uszkodzony (%d)." % result.error)
	return _apply(world, result.data.world)


func _apply(world: Node, data: Dictionary, deferred_status: bool = false) -> Error:
	_busy = true
	var was_paused := get_tree().paused
	get_tree().paused = true
	var error: Error = world.deserialize(data)
	if error == OK:
		_autosave_elapsed = 0.0
		_autosave_world_id = world.get_instance_id()
		_autosave_session_time = world.game_session.elapsed_seconds
	var flow := world.get_node_or_null("../GameFlowManager")
	# Porażka odtworzona przez świat ma pierwszeństwo przed poprzednią pauzą.
	get_tree().paused = was_paused or (flow != null and flow.get("state") == GameFlowManager.State.GAME_OVER)
	_busy = false
	last_error = error
	last_message = "Gra wczytana — zadania odtworzone." if error == OK else "Nie udało się odtworzyć świata (%d)." % error
	if deferred_status:
		status_changed.emit.call_deferred(last_message) # HUD jeszcze kończy _ready().
	else:
		status_changed.emit(last_message)
	return error


func request_load_game(game_scene: String = "res://scenes/main.tscn") -> Error:
	if _busy:
		return ERR_BUSY
	# Odczyt i pełna walidacja PRZED usunięciem menu lub obecnego świata.
	var result := read_save()
	if result.error != OK:
		return _report(result.error, "Zapis jest niedostępny lub uszkodzony (%d)." % result.error)
	_pending_data = result.data
	var was_paused := get_tree().paused
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(game_scene)
	if error != OK:
		clear_pending_load()
		get_tree().paused = was_paused
		return _report(error, "Nie udało się otworzyć sceny gry.")
	return OK


func apply_pending_load(world: Node) -> Error:
	if not has_pending_load():
		return ERR_DOES_NOT_EXIST
	var state: Dictionary = _pending_data.world
	clear_pending_load()
	return _apply(world, state, true)


func read_save() -> Dictionary:
	# Jeśli proces zakończył się między dwoma rename, poprzedni sprawdzony
	# zapis jest dostępny. Uszkodzonego istniejącego pliku nie podmieniamy cicho.
	if not FileAccess.file_exists(save_path) and FileAccess.file_exists(save_path + ".bak"):
		return _read_file(save_path + ".bak")
	return _read_file(save_path)


func _read_file(path: String) -> Dictionary:
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return {"error": FileAccess.get_open_error(), "data": {}}
	var length := file.get_length()
	if length < 44 or length > MAX_BYTES + 44 or file.get_32() != MAGIC:
		file.close()
		return {"error": ERR_FILE_CORRUPT, "data": {}}
	if file.get_32() != FORMAT_VERSION:
		file.close()
		return {"error": ERR_FILE_UNRECOGNIZED, "data": {}}
	var byte_count := file.get_32()
	if byte_count <= 0 or byte_count > MAX_BYTES or byte_count != length - 44:
		file.close()
		return {"error": ERR_FILE_CORRUPT, "data": {}}
	var expected_hash := file.get_buffer(32)
	var payload := file.get_buffer(byte_count)
	file.close()
	if payload.size() != byte_count or _digest(payload) != expected_hash:
		return {"error": ERR_FILE_CORRUPT, "data": {}}
	# bytes_to_var nie dekoduje obiektów: zapis nie może odtworzyć skryptu.
	var decoded: Variant = bytes_to_var(payload)
	if not decoded is Dictionary or decoded.get("version", -1) != FORMAT_VERSION or not decoded.get("world") is Dictionary:
		return {"error": ERR_FILE_CORRUPT, "data": {}}
	# Dimension-aware migration also validates the former layout before reindexing.
	# Reading never overwrites the player's old file; the next explicit save uses
	# the new dimensions, with the original kept by the regular backup transaction.
	var normalized := Validator.normalize_world(decoded.world)
	var error: Error = normalized.error
	if error == OK:
		decoded.world = normalized.data
	return {"error": error, "data": decoded if error == OK else {}}


func _write_snapshot(data: Dictionary, target_path: String = "") -> Error:
	var path := save_path if target_path.is_empty() else target_path
	var payload := var_to_bytes(data)
	if payload.size() > MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var temporary := path + ".tmp"
	var backup := path + ".bak"
	var file := FileAccess.open_compressed(temporary, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return FileAccess.get_open_error()
	file.store_32(MAGIC)
	file.store_32(FORMAT_VERSION)
	file.store_32(payload.size())
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	var error := file.get_error()
	file.close() # Zamyka też ostatni blok kompresora.
	if error != OK:
		return error
	var verified := _read_file(temporary)
	if verified.error != OK:
		return verified.error # Poprzedni zapis pozostaje nietknięty.
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup):
			error = DirAccess.remove_absolute(backup)
			if error != OK:
				return error
		error = DirAccess.rename_absolute(path, backup)
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temporary, path)
	if error != OK and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, path)
	if error == OK:
		last_raw_bytes = payload.size()
		var physical_file := FileAccess.open(path, FileAccess.READ)
		last_file_bytes = physical_file.get_length() if physical_file != null else 0
		if physical_file != null:
			physical_file.close()
	return error


func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()


func _report(error: Error, message: String) -> Error:
	last_error = error
	last_message = message
	status_changed.emit(message)
	return error
