extends RefCounted
## Equipment commands and presentation; the actor retains ownership and save fields.
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const HumanoidRig = preload("res://scripts/system/humanoid_visual_rig.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const Tutorial = preload("res://scripts/system/tutorial_progress.gd")
const SpatialAudio = preload("res://scripts/system/audio_manager.gd")

static func return_to_work(worker: Node3D) -> bool:
	if not worker.is_alive() or worker.state == worker.State.FALLING:
		return false
	var returning_sword: bool = WorkerRole.is_military(worker.role)
	var items: Array = worker.get_equipment_loadout().items if returning_sword else []
	var positions: Array[Vector3] = []
	var reserved: Array[AABB] = []
	for item: Dictionary in items:
		var material: int = worker.Loadout.material(item)
		var found: Array[Vector3] = worker._world._craft_output_positions(worker._planning_start(),1,material,reserved)
		if found.is_empty():
			worker.status_changed.emit("Brak wolnego miejsca na odłożenie wyposażenia. Zmień pozycję i spróbuj ponownie.")
			return false
		positions.append(found[0])
		var shape := Catalog.resource_shape(material) as BoxShape3D
		var half := shape.size*0.5+Vector3.ONE*0.01
		reserved.append(AABB(worker._world.to_local(found[0])-half,half*2.0))
	worker.role = worker.Role.CIVILIAN
	worker.unit_order = Orders.create()
	for index in range(items.size()):
		worker._world.spawn_resource_with_id(worker.Loadout.material(items[index]),positions[index],int(items[index].resource_id))
	worker._sync_equipment_health()
	worker.command_stop()
	worker.unit_order = Orders.create()
	worker.autonomy_enabled = true
	worker._apply_role_visual()
	if returning_sword:
		worker.role_changed.emit(worker.role)
		worker._world.play_world_sound(SpatialAudio.EQUIP_ARMOR,worker.global_position+Vector3.UP*0.9)
	worker.status_changed.emit("Wracam do pracy; odłożone wyposażenie można ponownie dostarczyć do stojaka.")
	return true


static func request(worker: Node3D, rack: Node3D) -> bool:
	if not worker.is_alive() or worker.state == worker.State.FALLING or worker.role != worker.Role.CIVILIAN or not worker.autonomy_enabled \
			or not is_instance_valid(rack) or rack.get("_world") != worker._world or not rack.is_available():
		return false
	if not rack.has_equipment():
		worker.status_changed.emit("Brak mieczy w zbrojowni!" if rack.loadout_key == Equipment.KNIGHT_KEY else "Brak kompletnego wyposażenia w zbrojowni!")
		return false
	var access: Vector3i = rack.get_access_cell(worker._planning_start(), worker)
	if access.x < 0:
		worker.status_changed.emit("Zbrojownia jest nieosiągalna.")
		return false
	if not rack.reserve_equipment(worker):
		worker.status_changed.emit("Wyposażenie zbrojowni jest już zarezerwowane.")
		return false
	# Zachowujemy nową rezerwację podczas porzucania cywilnego zadania.
	# Ponowne F nie może otworzyć okna, w którym ktoś zabierze ten sam miecz.
	var previous_rack := worker._equip_rack.get_ref() as Node3D if worker._equip_rack != null else null
	if is_instance_valid(previous_rack) and previous_rack != rack:
		previous_rack.release_equipment(worker)
	worker._equip_rack = null
	worker.abort_task("Idę do zbrojowni. Zwalniam zadanie i odkładam ładunek.")
	worker.unit_order = Orders.create()
	if not worker.is_alive():
		rack.release_equipment(worker)
		return false
	worker._equip_rack = weakref(rack)
	worker.state = worker.State.EQUIPPING
	if not worker.move_to(access):
		worker.abort_task("Zbrojownia jest nieosiągalna.")
		return false
	worker.status_changed.emit("EQUIPPING: idę po komplet wyposażenia.")
	return true


static func tick(worker: Node3D) -> void:
	var rack := worker._equip_rack.get_ref() as Node3D if worker._equip_rack != null else null
	if not is_instance_valid(rack) or not rack.is_available():
		worker.abort_task("Zbrojownia utraciła dostęp lub podporę.")
	elif not worker.is_moving and not rack.equip(worker):
		worker.abort_task("Nie dotarłem do zbrojowni — pozostaję cywilem.")


static func commit_knight(worker: Node3D, rack: Node3D) -> bool:
	# Tylko ukończone dojście, nigdy zdalna zmiana klasy lub leczenie spamem.
	if not worker.is_alive() or worker.role != worker.Role.CIVILIAN or worker.state != worker.State.EQUIPPING \
			or worker._equip_rack == null or worker._equip_rack.get_ref() != rack \
			or not is_instance_valid(rack) or not rack.is_available() \
			or not worker._at_anchor or worker.is_moving or not rack.can_access_from(worker.current_cell):
		return false
	if not rack.consume_equipment(worker):
		return false
	worker._release_marker_assignment()
	worker._equip_rack = null
	worker._panic_enemies.clear()
	worker._world.record_tutorial_goal(worker, Tutorial.Goal.EQUIPPED)
	worker.state = worker.State.GUARDING
	worker._knight_scan_time = 0.0
	worker._combat_time = 0.0
	worker._ranged_remaining = 0.0
	worker._apply_role_visual()
	worker.role_changed.emit(worker.role)
	worker._feedback.play_equipping()
	worker._world.play_world_sound(SpatialAudio.EQUIP_ARMOR,worker.global_position+Vector3.UP*0.9)
	worker.status_changed.emit("GUARDING: %s gotowy. Wykrywa wrogów w promieniu 8 m." % WorkerRole.role_name(worker.role))
	return true


static func release_reservation(worker: Node3D) -> void:
	var rack := worker._equip_rack.get_ref() as Node3D if worker._equip_rack != null else null
	if is_instance_valid(rack):
		rack.release_equipment(worker)


static func apply_visual(worker: Node3D) -> void:
	var visual := worker.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if visual != null:
		# Immutable shared role palette; flashes use a temporary per-unit copy.
		var material := HumanoidRig.worker_material(WorkerRole.is_military(worker.role))
		visual.material_override = material
	if is_instance_valid(worker._feedback): worker._feedback.refresh_rig_palette()
	for equipment in ["Sword", "Shield"]:
		var item := worker.get_node_or_null(equipment) as MeshInstance3D
		if item == null and WorkerRole.is_military(worker.role):
			item = MeshInstance3D.new()
			item.name = equipment
			var box := BoxMesh.new()
			box.size = Vector3(0.09, 0.85, 0.09) if equipment == "Sword" else Vector3(0.12, 0.6, 0.4)
			var metal := StandardMaterial3D.new()
			metal.albedo_color = Color(0.75, 0.84, 0.95)
			metal.metallic = 0.7
			box.material = metal
			item.mesh = box
			item.position = Vector3(0.38, 1.0, 0) if equipment == "Sword" else Vector3(-0.36, 1.0, 0)
			worker.add_child(item)
		if item != null:
			item.visible = WorkerRole.is_military(worker.role)
			if equipment == "Sword":
				item.mesh = preload("res://scripts/system/equipment_visuals.gd").weapon_mesh(worker.role)



	preload("res://scripts/system/equipment_visuals.gd").apply(worker)
