extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/equipment_loadout_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
var publication_errors := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _until(condition: Callable, seconds: float = 65.0) -> bool:
	for index in range(ceili(seconds*60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _observe(world: VoxelWorldManager, rack: WeaponRack) -> void:
	rack.equipment_changed.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
func _run() -> void:
	var scene := Fixture.create(self,true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(Data.install(),"install test-only kit without changing default balance")
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(7,0,3)
	rack.set_active(true)
	var command := world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":Data.KEY})
	_check(world.execute_game_command(command).accepted == 1,"ordinary versioned command selects empty rack kit")
	_check(world.execute_game_command(command).accepted == 0,"replayed configuration rejected")
	var ids: Array[int] = []
	for index in range(3):
		var plate := Vector3i(3+index*3,0,6)
		world._register_block(plate,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	for index in range(3):
		var material := [7,32,33][index] as C.BlockType
		var body := world.deposit_resource(material,Vector3i(3+index*3,0,6))
		_check(body != null,"actual stored kit item %d"%index)
		if body != null: ids.append(body.resource_id)
	var worker := world.get_workers()[0] as WorkerAI
	worker.move_speed = 4.0
	worker.autonomy_enabled = true
	_observe(world,rack)
	_check(await _until(func(): return rack._loadout_items.size() == 1),"native civilian supplies first item")
	_check(not worker.has_node("WornHead"),"partial rack does not create a worn helmet")
	_check(rack.charges == 0 and not rack.has_equipment() and not worker.request_rearm(rack),"partial kit cannot reserve or promote")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK,"partial physical kit restores")
	rack = world.get_weapon_rack()
	worker = world.get_workers()[0]
	worker.move_speed = 4.0
	_observe(world,rack)
	_check(rack._loadout_items.size() == 1 and rack.equipment_resource_id == ids[0],"partial checkpoint retains original weapon ID")
	_check(await _until(func(): return rack.charges == 1),"native civilian completes three independent deliveries")
	_check(rack._loadout_items.map(func(item: Dictionary): return item.resource_id) == ids,"every supplied item retains its original ID")
	_check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"full kit starts paid native rearm")
	var knight_id := world.get_entity_id(worker)
	var peer := Fixture.extra_worker(world,Vector3i(12,0,8),false)
	_check(not peer.request_rearm(rack),"whole kit reservation excludes a second worker")
	worker.command_stop()
	_check(rack.charges == 1 and rack._equipment_owner == null,"interruption returns whole reservation without consuming any item")
	worker.autonomy_enabled = true
	_check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1 and await _until(func(): return worker.role == WorkerAI.Role.KNIGHT),"native arrival commits complete kit")
	_check(worker.get_equipment_loadout().items.map(func(item: Dictionary): return item.resource_id) == ids and rack._loadout_items.is_empty() and rack.charges == 0,"atomic equip transfers every original ID")
	_check(worker.has_node("WornHead") and worker.get_node("WornHead").visible and worker.get_node("Shield").visible,"paid native arrival reveals only physically owned head/off-hand slots")
	var visual_snapshot := worker.serialize()
	var visual_next: int = world._entity_registry.next_id
	var collider_rest: Transform3D = worker.get_node("CollisionShape3D").transform
	var model_count := worker.get_child_count()
	for repeat in range(12): worker._apply_role_visual()
	_check(worker.serialize() == visual_snapshot and world._entity_registry.next_id == visual_next and worker.get_child_count() == model_count,"visual refresh reuses nodes and never mutates ownership or global IDs")
	var helmet_rest: Transform3D = worker.get_node("WornHead").transform
	worker._feedback._hurt = 1.0
	worker._feedback._apply_pose()
	_check(not worker.get_node("WornHead").transform.is_equal_approx(helmet_rest) and worker.get_node("CollisionShape3D").transform == collider_rest,"physical helmet follows hurt head bone without moving authoritative collider")
	worker._feedback.reset_pose()
	_check(worker.health == 100 and worker.max_health == 100 and worker.get_damage_profile().resistances.is_empty(),"extra gear grants no invented free HP or resistance")
	_check(publication_errors == 0,"synchronous rack observers see valid exclusive ownership")
	var details := preload("res://scripts/ui/unit_selection_details.gd").capture([worker])
	_check("Tarcza testowa" in details.tooltip and "Hełm testowy" in details.tooltip,"inspector identifies every physically owned extra item")
	checkpoint = world.serialize()
	var worn_index: int = checkpoint.workers.find_custom(func(record: Dictionary): return record.entity_id == knight_id)
	var peer_id := world.get_entity_id(peer)
	var incomplete := checkpoint.duplicate(true)
	incomplete.workers[worn_index].equipment_loadout.items.pop_back()
	_check(world.deserialize(incomplete) == ERR_FILE_CORRUPT and is_instance_valid(worker),"incomplete worn kit rejects before teardown")
	var collision := checkpoint.duplicate(true)
	collision.workers[worn_index].equipment_loadout.items[1].resource_id = peer_id
	_check(world.deserialize(collision) == ERR_FILE_CORRUPT and is_instance_valid(worker),"worn accessory cannot alias another entity")
	_check(world.deserialize(checkpoint) == OK,"fully equipped kit restores")
	worker = world.resolve_entity(knight_id) as WorkerAI
	_check(worker.get_equipment_loadout().items.map(func(item: Dictionary): return item.resource_id) == ids,"equipped checkpoint retains all original IDs")
	_check(worker.has_node("WornHead") and worker.get_node("WornHead").visible,"real equipped checkpoint rebuilds physical slot visuals")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		world.visual_feedback_enabled = true
		worker.set_selected(true)
		var selected: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selected)
		scene.get_node("CameraBase").set_process(false)
		var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
		camera.global_position = worker.global_position+Vector3(4,5,6)
		camera.look_at(worker.global_position-Vector3.UP*0.5)
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/equipment-loadout.png") == OK,"GPU captures physically paid multi-item knight")
	world.get_debris_pool().activations_per_frame = 0
	_check(worker.command_return_work(),"return preflights enough space for the complete kit")
	_check(not worker.get_node("WornHead").visible and not worker.get_node("Shield").visible,"return hides worn custom gear before physical drops are reused")
	var returned := world.serialize()
	for id: int in ids:
		_check(returned.debris.filter(func(item: Dictionary): return item.resource_id == id).size() == 1,"return queues original ID exactly once %d"%id)
	_check(worker.command_return_work() and world.serialize().debris.size() == returned.debris.size(),"repeated return cannot duplicate kit")
	_check(world.deserialize(checkpoint) == OK,"restore equipped checkpoint for death")
	worker = world.resolve_entity(knight_id) as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	world.visual_feedback_enabled = true
	world._feedback_budget = 20
	var death_next: int = world._entity_registry.next_id
	worker.take_damage(10000)
	var ghosts := world.get_node("Effects").get_children().filter(func(child): return child.get_script() == preload("res://scripts/combat/unit_death_visual.gd"))
	_check(ghosts.size() == 1 and ghosts[0].has_node("WornHead") and ghosts[0].get_node("WornHead").visible,"death copy keeps worn helmet after logical ownership has been dropped")
	_check(world._entity_registry.next_id == death_next and ghosts[0].find_children("*","CollisionObject3D",true,false).is_empty(),"copied slot visuals have no persistent IDs or physical bodies")
	var dead := world.serialize()
	for id: int in ids:
		_check(dead.debris.filter(func(item: Dictionary): return item.resource_id == id).size() == 1,"death queues original ID exactly once %d"%id)
	_check(worker._equipment_loadout.is_empty() and worker.equipment_resource_id == 0,"death clears every worn owner")
	_check(world.deserialize(dead) == OK,"deferred multi-item death drops restore")
	scene.free()
	print("%s: equipment loadout physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
