extends RefCounted
## Read-only physical ledger for the materials view. No claims or path queries.
const C = preload("res://scripts/economy/block_catalog.gd")

static func _entry(rows: Dictionary, material: int) -> Dictionary:
	if not rows.has(material):
		rows[material] = {"material_id":material,"name":C.resource_name(material as C.BlockType),
			"stored":0,"loose":0,"moving":0,"pending":0,"assigned":0,
			"delivered":0,"held":0,"required":0,"ordered":0,"shortfall":0}
	return rows[material]

static func _add(rows: Dictionary, field: String, material: int, quantity: int = 1) -> void:
	if quantity <= 0 or C.Economy.key_for_material(material).is_empty(): return
	var row := _entry(rows,material)
	row[field] = int(row[field]) + quantity

static func capture(manager: TaskManager, snapshot: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(manager) or not is_instance_valid(manager._world): return result
	var rows: Dictionary = {}
	for key: String in C.Economy.resource_keys(): _entry(rows,C.Economy.material_for_key(key))
	for field: String in ["stored","loose","moving"]:
		for material: int in snapshot.get(field,{}): _add(rows,field,material,int(snapshot[field][material]))
	var world := manager._world as VoxelWorldManager
	var warehouse := world.get_warehouse()
	var included: Dictionary = {}
	for task: Dictionary in manager.tasks:
		if not task.get("intent_active",true) or task.get("consumed",false) or not manager._needs_resource(task) or not manager._work_target_exists(task): continue
		included[task.id] = true
		for material: int in task.get("requirements",[]): _add(rows,"required",material)
		for material: int in task.get("delivered",[]):
			_add(rows,"delivered",material)
			_entry(rows,material).required -= 1
		if manager._is_crafting(task):
			_add(rows,"ordered",int(C.craft_output_material(task.station_id, str(task.get("recipe_key", "")))),C.craft_output_count(task.station_id, str(task.get("recipe_key", ""))))
		for input: Dictionary in task.get("inputs",[]):
			if input.get("withdrawn",false): continue
			var reference: WeakRef = input.get("resource") if input.get("loose",false) else warehouse._reservations.get(input.get("token",-1))
			var body := reference.get_ref() as Node3D if reference != null else null
			if not is_instance_valid(body) or body.is_queued_for_deletion() or body.get("picked_up") or int(body.get("material_id")) != int(input.material): continue
			if input.get("loose",false):
				if not manager._generation_matches(body,input) or manager._loose_build_reservations.get(body.get_instance_id(),-1) != task.id: continue
			elif not body.get("stored") or not body.get("sleeping"): continue
			_add(rows,"assigned",int(input.material))
	# A haul reservation is an existing loose body awaiting pickup, not free
	# stock. Snapshot.loose excludes it, so give it one transit credit here.
	for task: Dictionary in manager.tasks:
		if task.type != TaskManager.TaskType.HAUL or task.state != TaskManager.TaskState.RESERVED: continue
		var body := manager.get_resource(task)
		if body != null and not body.get("stored") and not body.get("picked_up") and body.get("sleeping"):
			_add(rows,"moving",int(body.get("material_id")))
	for worker: WorkerAI in world.get_workers():
		var material := int(worker.carried_material)
		if material == 0: continue
		if included.has(worker.current_task.get("id",-1)):
			_add(rows,"assigned",material)
		elif worker.state == WorkerAI.State.HAULING or worker.current_task.get("type",-1) == TaskManager.TaskType.HAUL:
			_add(rows,"moving",material)
		else: _add(rows,"held",material)
	for body: Node3D in warehouse._stock:
		if is_instance_valid(body) and not body.is_queued_for_deletion() and body.get("stored") and not body.get("picked_up") and not body.get("sleeping"):
			_add(rows,"moving",int(body.get("material_id")))
	var queued: Dictionary = world.get_debris_pool().pending_material_counts()
	for material: int in queued: _add(rows,"pending",material,int(queued[material]))
	for record: Dictionary in world._deferred_mined: _add(rows,"pending",int(record.material))
	for materials: Array in world._pending_salvage.values():
		for material: int in materials: _add(rows,"pending",material)
	for material: int in rows:
		var row: Dictionary = rows[material]
		row.required = maxi(0,int(row.required))
		row.shortfall = maxi(0,int(row.required)-int(row.stored)-int(row.loose)-int(row.moving)-int(row.pending)-int(row.assigned))
		result.append(row)
	result.sort_custom(func(a: Dictionary,b: Dictionary):
		var ag := C.Economy.stack_group_for_material(a.material_id)
		var bg := C.Economy.stack_group_for_material(b.material_id)
		return ag < bg if ag != bg else int(a.material_id) < int(b.material_id))
	return result
