extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
var closest := INF
var worker: WorkerAI
var stopped: WorkerAI
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds := 8.0) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		closest = minf(closest,worker.global_position.distance_to(stopped.global_position))
		await physics_frame
		await process_frame
	return bool(condition.call())
func _test_free_face() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var plate := Vector3i(8, 0, 3)
	world._register_block(plate, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var carrier := world.get_workers()[0] as WorkerAI
	var inventory := world.get_warehouse()
	var nearest := plate + Vector3i.LEFT
	var far := plate + Vector3i.RIGHT
	var choose := func(): return inventory.get_access_cell(plate, carrier.current_cell, null, C.BlockType.WOOD_PLANK, carrier)
	_check(choose.call() == nearest, "shortest free warehouse approach wins")
	for offset in [Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]:
		Fixture.extra_worker(world, plate + offset, true)
	_check(choose.call() == far, "free far side wins over a nearby idle civilian")
	var plank := inventory.deposit_resource(C.BlockType.WOOD_PLANK, plate)
	_check(is_instance_valid(plank), "one physical plank is available for collection")
	if not is_instance_valid(plank):
		scene.free()
		return
	var original_id := int(plank.get("resource_id"))
	var collect := func(): return inventory.get_access_cell(plate, carrier.current_cell, plank, C.BlockType.AIR, carrier)
	_check(collect.call() == far, "ingredient pickup also avoids an idle civilian at the nearest face")
	Fixture.extra_worker(world, far, true)
	_check(collect.call() == nearest, "pickup keeps a yielding approach when all faces are crowded")
	_check(world.resolve_resource(original_id) == plank and inventory._stockpile_for(plank) == plate,
		"approach selection preserves the same stored ingredient")
	_check(choose.call() == nearest, "yielding neighbors still allow access in a crowded aisle")
	scene.free()


func _run() -> void:
	_test_free_face()
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var ground := scene.get_node("Ground") as StaticBody3D
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	var blocked := Vector3i(8,0,3)
	var alternate := Vector3i(12,0,3)
	for cell: Vector3i in [blocked,alternate]: world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	worker = world.get_workers()[0] as WorkerAI
	var worker_id := world.get_entity_id(worker)
	worker.autonomy_enabled = true
	worker.move_speed = 2.5
	stopped = Fixture.extra_worker(world,blocked,true)
	var stopped_id := world.get_entity_id(stopped)
	stopped.command_stop()
	var plank := world.spawn_debris(C.BlockType.WOOD_PLANK,world.to_global(Vector3(5.5,1.3,3.5)))
	var id: int = plank.resource_id
	_check(await _until(func(): return worker.state == WorkerAI.State.HAULING and not worker.is_moving and worker._warehouse == blocked and worker._storage_waiting_for_clearance),"hauler reaches real occupied delivery plate with original cargo")
	var before := worker.polling_metrics.duplicate(true)
	var reason := ""
	for index in range(20): reason = Help.worker_reason(worker)
	_check(reason.contains("Paletę zajmuje"),"waiting carrier reports physical plate occupancy")
	_check(worker.polling_metrics == before,"occupancy explanation never searches routes or changes work polling")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var selection: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selection)
		var hud := scene.get_node("MainHUD") as MainHUD
		hud.refresh_general_cards()
		await process_frame
		await process_frame
		_check(hud.unit_orders_panel.explanation.text.contains("Paletę zajmuje"),"selected carrier shows concrete blockage in the actual panel")
		_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"warehouse wait explanation leaves task cards accessible at 720p")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/occupied-delivery.png") == OK,"GPU exports occupied delivery explanation")
	_check(await _until(func(): return world.resolve_resource(id) is StoredResource and worker.carried_material == C.BlockType.AIR),"occupied plate redirects native cargo to another compatible reachable warehouse")
	var body := world.resolve_resource(id) as Node3D
	_check(is_instance_valid(body) and world.get_warehouse()._stockpile_for(body) == alternate,"same plank is stored on clear alternate plate")
	_check(stopped.current_cell == blocked and stopped.unit_order.kind == Orders.Kind.STOP,"delivery does not override player Stop on the occupied plate")
	_check(closest >= 0.55,"retargeted haul preserves native capsule separation")
	_check(not Help.worker_reason(worker).contains("Paletę zajmuje"),"successful delivery clears old occupancy explanation")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER,alternate,{"material_key":"ore","max_count":4})).accepted == 1,"filter leaves only the occupied plate compatible with the next plank")
	var second := world.spawn_debris(C.BlockType.WOOD_PLANK,world.to_global(Vector3(5.5,1.3,3.5)))
	var second_id: int = second.resource_id
	_check(await _until(func(): return worker._storage_waiting_for_clearance and worker.get_carried_resource_id() == second_id),"carrier recognizes no clear compatible alternate plate")
	await create_timer(0.8).timeout
	_check(worker._warehouse == blocked and worker.get_carried_resource_id() == second_id and not worker.is_moving,"failed retarget preserves original destination and one carried identity")
	var waiting := world.serialize()
	_check(world.deserialize(waiting) == OK,"occupied destination and carried second plank survive checkpoint")
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	worker = world.resolve_entity(worker_id) as WorkerAI
	stopped = world.resolve_entity(stopped_id) as WorkerAI
	_check(await _until(func(): return worker._storage_waiting_for_clearance and worker.get_carried_resource_id() == second_id),"restored carrier still waits safely while only compatible plate is blocked")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER,alternate,{"material_key":"","max_count":4})).accepted == 1,"player can reopen a compatible alternate without moving stopped unit")
	_check(await _until(func(): return world.resolve_resource(second_id) is StoredResource and worker.carried_material == C.BlockType.AIR),"same waiting cargo automatically reaches reopened alternate storage")
	_check(stopped.current_cell == blocked and stopped.unit_order.kind == Orders.Kind.STOP and closest >= 0.55,"restored and reopened delivery still respects Stop and capsule spacing")
	var snapshot := world.serialize()
	var originals: Array = snapshot.debris.filter(func(item: Dictionary): return item.resource_id == id)
	_check(originals.size() == 1 and originals[0].stored and originals[0].material_id == C.BlockType.WOOD_PLANK,"retargeting creates one stored original identity rather than another drop")
	_check(snapshot.debris.size() == 2 and snapshot.debris.any(func(item: Dictionary): return item.resource_id == second_id and item.stored),"two original planks are the only physical outputs after both deliveries")
	_check(world.deserialize(snapshot) == OK and world.resolve_resource(id) is StoredResource,"occupied-delivery checkpoint restores exact stored plank")
	scene.free()
	print("%s: occupied warehouse delivery native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
