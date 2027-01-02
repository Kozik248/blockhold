extends RefCounted
## A value snapshot for the HUD. No refresh, allocation, planning or path search.
const C = preload("res://scripts/economy/block_catalog.gd")
const INVALID := Vector3i(-1, -1, -1)

static func capture(manager: TaskManager) -> Dictionary:
	var snapshot := {"stored": {}, "loose": {}, "moving": {}, "capacity": {}, "warehouse": false,
		"queue_counts": {"pending": 0, "reserved": 0, "inactive": 0}}
	if not is_instance_valid(manager) or not is_instance_valid(manager._world):
		return snapshot
	var world := manager._world as VoxelWorldManager
	var warehouse := world.get_warehouse()
	var cells := warehouse.get_stockpile_cells()
	snapshot.warehouse = not cells.is_empty()
	for key: String in C.Economy.resource_keys():
		for material_index: int in C.Economy.resource(key).aliases:
			var material := material_index as C.BlockType
			var capacity := false
			for cell: Vector3i in cells:
				if warehouse._accepts(cell, material):
					capacity = true
					break
			snapshot.capacity[material_index] = capacity
	var reserved := warehouse._reserved_bodies()
	for body: Node3D in warehouse._stock:
		if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.get("stored") or body.get("picked_up"):
			continue
		if body.get("sleeping") and not reserved.has(body):
			_add(snapshot.stored, int(body.get("material_id")))
	var debris := world.get_node_or_null("Debris")
	var hauling: Dictionary = {}
	for task: Dictionary in manager.tasks:
		if task.type == TaskManager.TaskType.HAUL and task.state == TaskManager.TaskState.RESERVED:
			hauling[int(task.resource_id)] = true
		if not task.has("marker"):
			if not task.get("intent_active", true):
				snapshot.queue_counts.inactive += 1
			elif task.state == TaskManager.TaskState.RESERVED:
				snapshot.queue_counts.reserved += 1
			else:
				snapshot.queue_counts.pending += 1
	if debris != null:
		for body: Node3D in debris.get_children():
			if body.is_queued_for_deletion() or not body.has_method("is_available") or body.get("stored") or body.get("picked_up"):
				continue
			var material := int(body.get("material_id"))
			if manager._loose_resource_available(body) and not hauling.has(body.get_instance_id()):
				_add(snapshot.loose, material)
			elif not body.get("sleeping"):
				_add(snapshot.moving, material)
	snapshot.pending_reasons = pending_reasons(manager, snapshot)
	return snapshot

static func _add(counts: Dictionary, material: int) -> void:
	counts[material] = int(counts.get(material, 0)) + 1

static func _result(task: Dictionary, code: String, text: String, missing: Dictionary = {}) -> Dictionary:
	return {"task_id": int(task.get("id", -1)), "code": code, "text": text, "missing": missing}

static func missing_materials(requirements: Array, available: Dictionary) -> Dictionary:
	var missing: Dictionary = {}
	for material in requirements:
		_add(missing, int(material))
	for material: int in missing.keys():
		missing[material] = maxi(0, int(missing[material]) - int(available.get(material, 0)))
		if missing[material] == 0:
			missing.erase(material)
	return missing

static func task_reason(manager: TaskManager, task: Dictionary, snapshot: Dictionary) -> Dictionary:
	if not task.get("intent_active", true):
		return _result(task, "INACTIVE", "Zlecenie jest nieaktywne.")
	if task.state == TaskManager.TaskState.RESERVED:
		return _result(task, "RESERVED", "Zlecenie wykonuje inny cywil.")
	if not is_instance_valid(manager._world):
		return _result(task, "WORLD_UNAVAILABLE", "Świat jest niedostępny.")
	if task.type == TaskManager.TaskType.HAUL:
		var body := manager.get_resource(task)
		if body == null:
			return _result(task, "RESOURCE_UNAVAILABLE", "Surowiec nie jest już dostępny do odbioru.")
		if not snapshot.warehouse:
			return _result(task, "NO_WAREHOUSE", "Brak ukończonego magazynu. Zbuduj Magazyn z katalogu.")
		var material := int(body.get("material_id"))
		if not snapshot.capacity.get(material, false):
			return _result(task, "CAPACITY", "Magazyn nie przyjmie surowca: %s. Zbuduj kolejny Magazyn lub opróżnij pasujący stos." % C.resource_name(material as C.BlockType))
		return _result(task, "READY", "Surowiec czeka na odbiór; zachowaj dojście do magazynu.")
	if not manager._needs_resource(task):
		return _result(task, "READY", "Zlecenie czeka na dostępnego cywila i dojście.")
	if not manager._work_target_exists(task):
		return _result(task, "TARGET_GONE", "Cel lub stanowisko zlecenia zostało usunięte albo zastąpione.")
	if not manager._work_target_ready(task):
		return _result(task, "BUILD_NOT_READY", "Plan czeka na rzeczywistą podporę lub zwolnienie zajętego miejsca. Ukończ wcześniejsze przęsło albo odbierz stos z obrysu budowli.")
	if manager._station_busy(task):
		return _result(task, "STATION_BUSY", "Stanowisko jest zajęte przez inne zlecenie. Poczekaj na zakończenie partii.")
	if task.type == TaskManager.TaskType.CRAFT_SWORD and not snapshot.warehouse:
		return _result(task, "NO_WAREHOUSE", "Kuźnia wymaga ukończonego magazynu z rudą i deską. Zbuduj Magazyn i poczekaj na dostawy.")
	var requirements: Array = task.get("requirements", [])
	var missing := missing_materials(requirements, snapshot.stored)
	if snapshot.warehouse and missing.is_empty():
		return _result(task, "READY", "Komplet składników jest wolny w magazynie; zachowaj dojście.")
	if task.type != TaskManager.TaskType.CRAFT_SWORD:
		var loose_missing := missing_materials(requirements, snapshot.loose)
		if loose_missing.is_empty():
			return _result(task, "READY", "Komplet luźnych składników czeka na odbiór.")
		if not snapshot.warehouse or _missing_count(loose_missing) < _missing_count(missing):
			missing = loose_missing
	var names: Array[String] = []
	var production: Array[String] = []
	for material: int in missing:
		names.append("%d × %s" % [int(missing[material]), C.resource_name(material as C.BlockType)])
		if manager._production_stations(material as C.BlockType, task.target_cell).is_empty():
			for station_id: C.BlockType in C.BUILDABLE_IDS:
				for key: String in manager._station_recipe_keys(station_id):
					if C.craft_output_material(station_id, key) == material and not C.craft_inputs(station_id, key).is_empty():
						var producer := C.display_name(station_id)
						if not producer in production: production.append(producer)
	var text := "Brak wolnego kompletu składników: %s. Dostarcz materiały; zarezerwowane sztuki należą do innych zleceń." % ", ".join(names)
	if task.type == TaskManager.TaskType.CRAFT_SWORD:
		text += " Składniki miecza muszą być razem w magazynie."
	if not production.is_empty():
		text += " Brakuje ukończonego stanowiska produkcji: %s." % ", ".join(production)
		return _result(task, "NO_PRODUCER", text, missing)
	return _result(task, "MATERIALS", text, missing)

static func _missing_count(missing: Dictionary) -> int:
	var count := 0
	for amount: int in missing.values():
		count += amount
	return count

static func marker_reason(worker: WorkerAI, snapshot: Dictionary) -> String:
	var marker := worker.assigned_marker()
	if marker != null and worker._pathfinder._ordinary_pending:
		return "Przejścia są przeliczane. Ekipa, cel i towar pozostają; praca wznowi się automatycznie."
	if marker != null and worker._marker_navigation_waiting and worker.carried_material > C.BlockType.AIR \
		and snapshot.get("warehouse", false) and not snapshot.get("capacity", {}).get(worker.carried_material, false):
		return "Magazyny są pełne. Pracownik zachowuje niesiony towar i przydział; zwolnij miejsce lub zbuduj zgodny magazyn."
	if marker != null and not marker.work_enabled and worker.state != WorkerAI.State.HAULING:
		if marker.task_type == TaskMarker3D.TaskType.TUNNEL:
			return "Tunel jest wstrzymany. Wybierz Wznów na karcie flagi; ekipa pozostaje przypisana."
		return ("Strefa zbierania" if marker.task_type == TaskMarker3D.TaskType.CLEANUP else ("Strefa ścinania" if marker.task_type == TaskMarker3D.TaskType.FORESTRY else "Kopalnia")) + " jest wstrzymana. Wybierz Wznów na karcie flagi; ekipa pozostaje przypisana."
	if worker._marker_spawn_pending:
		return "Urobek czeka na gotową fizykę terenu i wolne ciało zasobu. Cywil wznowi odbiór automatycznie."
	var manager := worker._tasks
	if not is_instance_valid(manager):
		return "Kolejka kopalni jest niedostępna."
	var receipts: Array = manager._marker_drops.get(worker.get_instance_id(), [])
	for entry: Dictionary in receipts:
		var reference := entry.get("resource") as WeakRef
		var body := reference.get_ref() as Node3D if reference != null else null
		if not manager._generation_matches(body, entry) or body.is_queued_for_deletion() or body.get("picked_up") or body.get("stored"):
			continue
		if not snapshot.warehouse:
			return "Brak ukończonego magazynu. Urobek może posłużyć do jego budowy."
		if not body.is_available():
			return "Urobek jeszcze opada. Cywil poczeka na jego zatrzymanie."
		var material := int(body.get("material_id"))
		if not snapshot.capacity.get(material, false):
			return "Brak miejsca na urobek: %s. Zbuduj kolejny Magazyn lub opróżnij pasujący stos; cywil wznowi dostawę." % C.resource_name(material as C.BlockType)
		return "Urobek jest gotowy do odbioru. Cywil odniesie go do magazynu."
	if marker != null and marker.filter_blocks_upper_layer():
		return "Filtr kopalni pomija bloki górnej warstwy. Włącz ich materiał na karcie flagi, aby odsłonić niższe cele."
	if marker != null and marker.task_type == TaskMarker3D.TaskType.FORESTRY:
		return "Cywil należy do strefy ścinania: czeka na dostępne drzewo lub transport kłód. Pusta strefa pozostaje; Do pracy zwalnia przydział."
	if marker != null and marker.task_type == TaskMarker3D.TaskType.CLEANUP:
		return "Cywil należy do strefy zbierania: czeka na luźny towar zgodny z filtrem i wolny magazyn. Inne rezerwacje mają pierwszeństwo. Do pracy zwalnia przydział."
	if marker != null and marker.task_type == TaskMarker3D.TaskType.TUNNEL:
		return "Górnik szuka dostępnego frontu tunelu. Odsłoń wejście na wysokości podłogi, sprawdź filtry i obejmij cały obrys dużych bloków; ekipa pozostaje przypisana."
	return "Cywil należy do flagi: czeka na wolny blok górnej warstwy lub dojście. Do pracy zwalnia przydział."

static func pending_reasons(manager: TaskManager, snapshot: Dictionary, limit: int = 3) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not is_instance_valid(manager):
		return results
	var seen: Dictionary = {}
	for task: Dictionary in manager.tasks:
		if task.has("marker") or task.state != TaskManager.TaskState.PENDING or not task.get("intent_active", true):
			continue
		var reason := task_reason(manager, task, snapshot)
		if reason.code == "READY":
			continue
		if not seen.has(reason.text):
			seen[reason.text] = true
			results.append(reason)
		if results.size() >= maxi(1, limit):
			break
	return results
